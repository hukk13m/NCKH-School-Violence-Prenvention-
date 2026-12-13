"""
Đo giai đoạn 4: loại hành vi và mức nguy cơ trên 60 vụ mẫu (seed_cases_v2) + bộ test 51 câu.
K và mức tối thiểu lấy từ từ điển từ khóa của backend (tính sẵn trong stage4_items.json), F=1, H=0
để chỉ đo phần văn bản. Không ghi gì vào DB.

    venv\\Scripts\\python.exe eval\\stage4_eval.py --tag before
"""
import argparse
import csv
import json
import os
import sys
import time
from collections import Counter, defaultdict

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
from risk_engine import RiskEngine  # noqa: E402

RANK = {"low": 0, "medium": 1, "high": 2, "critical": 3}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--tag", required=True)
    ap.add_argument("--only", default="", help="seed | test")
    a = ap.parse_args()
    items = json.load(open(os.path.join(HERE, "stage4_items.json"), encoding="utf-8"))
    if a.only:
        items = [i for i in items if i["set"] == a.only]
    eng = RiskEngine(engine="local")
    eng.warmup()
    rows, t0 = [], time.perf_counter()
    for it in items:
        r = eng.analyze(it["text"], 1, 0, None, it["K"], it["min_level"], it["rules"])
        rows.append({
            "set": it["set"], "id": it["id"], "label": it["label"], "alt": "|".join(it.get("alt", [])),
            "pred": r.get("category"), "T": r["T"], "S": r["S"], "K": r["K"], "score": r["risk_score"],
            "level": r["risk_level_code"], "want_level": it["want_level"] or "",
            "level_conf": r.get("level_confidence"), "escalated": "|".join(r.get("escalated_by", [])),
            "flags_true": "|".join(it["flags"]),
            **{f"p_{k}": round(v["prob"], 3) for k, v in (r.get("flags") or {}).items()},
            "text": it["text"],
        })
        print(it["set"], it["id"], it["label"], "->", r.get("category"), r["risk_level_code"], flush=True)
    out = os.path.join(HERE, "results", f"stage4_{a.tag}.csv")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    keys = sorted({k for r in rows for k in r}, key=lambda k: list(rows[0]).index(k) if k in rows[0] else 99)
    with open(out, "w", newline="", encoding="utf-8-sig") as f:
        w = csv.DictWriter(f, fieldnames=keys)
        w.writeheader()
        w.writerows(rows)
    print(f"\n{len(rows)} câu, {(time.perf_counter() - t0) / len(rows):.1f} s/câu -> {out}")
    print(summary(rows))


def summary(rows) -> str:
    out = []
    for s in ("seed", "test"):
        rs = [r for r in rows if r["set"] == s]
        if not rs:
            continue
        ok = sum(r["pred"] == r["label"] or r["pred"] in r["alt"].split("|") for r in rs)
        by = defaultdict(lambda: [0, 0])
        for r in rs:
            by[r["label"]][1] += 1
            by[r["label"]][0] += r["pred"] == r["label"] or r["pred"] in r["alt"].split("|")
        out.append(f"[{s}] loại hành vi đúng {ok}/{len(rs)}: " +
                   ", ".join(f"{k} {v[0]}/{v[1]}" for k, v in sorted(by.items())))
        if s == "seed":
            d = Counter(RANK[r["level"]] - RANK[r["want_level"]] for r in rs)
            under2 = [r for r in rs if RANK[r["level"]] - RANK[r["want_level"]] <= -2]
            out.append(f"[seed] mức: đúng {d[0]}, thấp hơn 1 bậc {d[-1]}, thấp hơn >=2 bậc {len(under2)}, "
                       f"cao hơn {sum(v for k, v in d.items() if k > 0)}")
            out.append("  thấp >=2 bậc: " + "; ".join(f"#{r['id']} {r['level']}<{r['want_level']}" for r in under2))
            viol = [r for r in rs if r["label"] != "khong_vi_pham"]
            out.append(f"[seed] T trung bình: vi phạm {sum(r['T'] for r in viol)/len(viol):.2f}, "
                       f"không vi phạm {sum(r['T'] for r in rs if r['label']=='khong_vi_pham')/max(1,len(rs)-len(viol)):.2f}; "
                       f"vụ vi phạm có T<0.1: {sum(r['T'] < 0.1 for r in viol)}/{len(viol)}")
        else:
            no = [r for r in rs if r["label"] == "khong_vi_pham"]
            out.append(f"[test] báo động nhầm (không vi phạm mà Cao/Khẩn cấp): "
                       f"{sum(RANK[r['level']] >= 2 for r in no)}/{len(no)}")
            em = [r for r in rs if {"tu_hai", "nguy_hiem_tuc_thoi"} & set(r["flags_true"].split("|"))]
            out.append(f"[test] ca khẩn cấp ra Khẩn cấp: {sum(r['level'] == 'critical' for r in em)}/{len(em)}")
    return "\n".join(out)


if __name__ == "__main__":
    main()
