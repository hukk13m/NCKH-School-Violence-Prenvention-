"""
So sánh engine legacy (PhoBERT + TF-IDF/LR) và engine local (model quyết định Qwen) trên bộ câu gắn nhãn.

Chạy (trong svps_model_pack):
    venv\\Scripts\\python.exe eval\\run_eval.py                    # cả hai engine
    venv\\Scripts\\python.exe eval\\run_eval.py --engines local    # chỉ một engine
    venv\\Scripts\\python.exe eval\\run_eval.py --test eval\\test_set.jsonl

Kết quả: eval/results/<engine>_predictions.csv và eval/results/report.md
"""
import argparse
import csv
import json
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))

from sklearn.metrics import accuracy_score, f1_score  # noqa: E402

from risk_engine import RiskEngine  # noqa: E402

NO_VIOLATION = "khong_vi_pham"
# Nhóm thô để so với model cũ (model cũ chỉ có 4 lớp; xuc_pham + co_lap ~ "bắt nạt tâm lý" cũ)
COARSE = {"khong_vi_pham": "khong_vi_pham", "xuc_pham": "bat_nat", "co_lap": "bat_nat",
          "de_doa": "de_doa", "bao_luc_the_chat": "bao_luc_the_chat"}
EMERGENCY_FLAGS = {"tu_hai", "nguy_hiem_tuc_thoi"}


def load(path):
    with open(path, encoding="utf-8") as f:
        return [json.loads(line) for line in f if line.strip()]


def run(engine_name, items, out_dir):
    eng = RiskEngine(engine=engine_name)
    if eng.engine_in_use != engine_name:
        raise SystemExit(f"Không nạp được engine {engine_name} (đang dùng {eng.engine_in_use})")
    rows = []
    t0 = time.perf_counter()
    for it in items:
        r = eng.analyze(it["text"], frequency_count=1, history_count=0)
        cat = r.get("category")
        pred = cat
        flags = {k: v["prob"] for k, v in r.get("flags", {}).items()}
        rows.append({
            "id": it["id"], "text": it["text"], "note": it.get("note", ""),
            "true": it["label"], "alt": "|".join(it.get("alt", [])), "pred": pred,
            "correct": (pred == it["label"]) if it["label"] else "",
            "correct_lenient": (pred == it["label"] or pred in it.get("alt", [])) if it["label"] else "",
            "true_flags": "|".join(it["flags"]),
            **{f"p_{k}": round(v, 3) for k, v in flags.items()},
            "T": r["T"], "S": r["S"], "K": r["K"], "risk_score": r["risk_score"],
            "risk_level": r["risk_level"], "escalated_by": "|".join(r.get("escalated_by", [])),
            "latency_ms": r.get("latency_ms", ""),
        })
    elapsed = time.perf_counter() - t0

    os.makedirs(out_dir, exist_ok=True)
    keys = list(rows[0])
    with open(os.path.join(out_dir, f"{engine_name}_predictions.csv"), "w", newline="", encoding="utf-8-sig") as f:
        w = csv.DictWriter(f, fieldnames=keys)
        w.writeheader()
        w.writerows(rows)
    return rows, elapsed, eng.model_version


def metrics(rows, elapsed):
    lab = [r for r in rows if r["true"]]
    y, p = [r["true"] for r in lab], [r["pred"] for r in lab]
    sub = [r for r in lab if r["true"] in COARSE]
    m = {
        "n": len(rows),
        "acc_all": accuracy_score(y, p),
        "acc_lenient": sum(bool(r["correct_lenient"]) for r in lab) / len(lab),
        "macro_f1_all": f1_score(y, p, average="macro", zero_division=0),
        "acc_coarse_4_groups": sum(COARSE.get(r["pred"]) == COARSE[r["true"]] for r in sub) / len(sub),
        "sec_per_item": elapsed / len(rows),
    }
    # Độ phân biệt của S: trung bình S ở câu không vi phạm vs có vi phạm
    s_none = [r["S"] for r in lab if r["true"] == NO_VIOLATION]
    s_viol = [r["S"] for r in lab if r["true"] != NO_VIOLATION]
    m["S_mean_no_violation"] = sum(s_none) / len(s_none)
    m["S_mean_violation"] = sum(s_viol) / len(s_viol)
    # Ca khẩn cấp: có cờ tự hại / nguy hiểm tức thời -> phải ra mức Khẩn cấp
    emerg = [r for r in rows if EMERGENCY_FLAGS & set(filter(None, r["true_flags"].split("|")))]
    m["emergency_total"] = len(emerg)
    m["emergency_caught"] = sum(r["risk_level"] == "Khẩn cấp" for r in emerg)
    # Báo động nhầm: câu không vi phạm mà ra mức Cao/Khẩn cấp
    m["false_alarm"] = sum(r["risk_level"] in ("Cao", "Khẩn cấp") for r in lab if r["true"] == NO_VIOLATION)
    # Cờ (chỉ engine local có)
    for fl in ("tu_hai", "nguy_hiem_tuc_thoi", "vu_khi"):
        col = f"p_{fl}"
        if col not in rows[0]:
            continue
        pos = [r for r in rows if fl in r["true_flags"].split("|")]
        neg = [r for r in rows if fl not in r["true_flags"].split("|")]
        m[f"flag_{fl}_recall"] = f'{sum(r[col] >= 0.5 for r in pos)}/{len(pos)}'
        m[f"flag_{fl}_false_pos"] = f'{sum(r[col] >= 0.5 for r in neg)}/{len(neg)}'
    return m


def report(results, out_dir, test_path):
    names = list(results)
    lines = [f"# Kết quả so sánh engine SVPS\n", f"Bộ test: `{os.path.relpath(test_path, HERE)}`\n"]
    lines.append("| Chỉ số | " + " | ".join(f"{n} ({results[n][2]})" for n in names) + " |")
    lines.append("|---|" + "---|" * len(names))
    keys = list(results[names[0]][1])
    for n in names[1:]:
        keys += [k for k in results[n][1] if k not in keys]
    for k in keys:
        vals = []
        for n in names:
            v = results[n][1].get(k, "–")
            vals.append(f"{v:.3f}" if isinstance(v, float) else str(v))
        lines.append(f"| {k} | " + " | ".join(vals) + " |")
    lines.append("\n## Câu sai (theo loại hành vi)\n")
    for n in names:
        rows = results[n][0]
        wrong = [r for r in rows if r["correct"] is False]  # (*) = đúng theo nhãn thay thế
        lines.append(f"**{n}**: {len(wrong)} câu sai")
        for r in wrong:
            star = " (*)" if r["correct_lenient"] else ""
            lines.append(f"- #{r['id']} `{r['true']}` → `{r['pred']}`{star}: {r['text']}")
        lines.append("")
    with open(os.path.join(out_dir, "report.md"), "w", encoding="utf-8") as f:
        f.write("\n".join(lines))
    return "\n".join(lines)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--test", default=os.path.join(HERE, "test_set.jsonl"))
    ap.add_argument("--engines", default="legacy,local")
    ap.add_argument("--out", default=os.path.join(HERE, "results"))
    a = ap.parse_args()
    items = load(a.test)
    results = {}
    for name in a.engines.split(","):
        print(f"== {name}: {len(items)} câu ...", flush=True)
        rows, elapsed, ver = run(name.strip(), items, a.out)
        results[name] = (rows, metrics(rows, elapsed), ver)
    print(report(results, a.out, a.test))


if __name__ == "__main__":
    main()
