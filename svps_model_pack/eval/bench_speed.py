"""
Đo tốc độ engine local cho MỘT phản ánh (ngân sách: backend chỉ chờ 8 giây).

    venv\\Scripts\\python.exe eval\\bench_speed.py --model Qwen/Qwen3-1.7B [--threads 8]

In ra: thời gian/phản ánh khi dùng KV-cache phần đầu và khi không dùng, và độ lệch xác suất
giữa hai cách (phải ~0, nếu không là cache bị sai).
"""
import argparse
import os
import statistics
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))

from risk_engine import LocalEngine, load_config  # noqa: E402

SAMPLES = [
    "Mày mà méc cô thì tan học biết tay tao.",
    "Bạn A nhắn trong nhóm lớp rằng sẽ đánh em sau giờ học và kêu mọi người không chơi với em nữa.",
    "Hôm nay lớp em đi tham quan bảo tàng, mọi người rất vui.",
]


def run(engine, cached: bool, threads):
    engine.model.prefix_cache = None if cached else False
    times, outs = [], []
    engine.text_scores({"mo_ta": SAMPLES[0]})  # khởi động
    for s in SAMPLES:
        t0 = time.perf_counter()
        r = engine.text_scores({"mo_ta": s})
        times.append(time.perf_counter() - t0)
        outs.append(r)
    mode = engine.model.prefix_cache
    return times, outs, mode


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--model", required=True)
    ap.add_argument("--threads", type=int, default=None)
    ap.add_argument("--no-compare", action="store_true", help="bỏ qua lượt chạy không-cache")
    a = ap.parse_args()

    cfg = load_config()
    cfg["local_model"]["name"] = a.model
    cfg["local_model"]["num_threads"] = a.threads
    os.environ.pop("SVPS_LOCAL_MODEL", None)
    t0 = time.perf_counter()
    eng = LocalEngine(cfg)
    print(f"model={a.model} threads={eng.model.torch.get_num_threads()} load={time.perf_counter()-t0:.1f}s")

    tc, oc, mode = run(eng, True, a.threads)
    print(f"cache={'ON' if mode else 'OFF (không hỗ trợ)'}: "
          f"trung bình {statistics.mean(tc):.2f}s/phản ánh  ({', '.join(f'{t:.2f}' for t in tc)})")
    for s, r in zip(SAMPLES, oc):
        top = max(r["probabilities"].items(), key=lambda kv: kv[1])
        print(f"  T={r['T']:.2f} S={r['S']:.2f} top={top[0]}:{top[1]:.2f} | {s[:50]}")

    if mode and not a.no_compare:
        tn, on, _ = run(eng, False, a.threads)
        diff = max(abs(oc[i]["probabilities"][k] - on[i]["probabilities"][k])
                   for i in range(len(SAMPLES)) for k in oc[i]["probabilities"])
        print(f"cache=OFF: trung bình {statistics.mean(tn):.2f}s/phản ánh | lệch xác suất tối đa {diff:.4f}")


if __name__ == "__main__":
    main()
