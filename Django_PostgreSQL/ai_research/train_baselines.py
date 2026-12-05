"""
Huấn luyện và so sánh các baseline (mục 7.3): luật từ khóa, TF-IDF + LR, TF-IDF + SVM, BiLSTM.

    cd Django_PostgreSQL
    venv/bin/python ai_research/build_dataset.py
    venv/bin/python ai_research/train_baselines.py                    # tất cả mô hình
    venv/bin/python ai_research/train_baselines.py --models lr svm    # chọn mô hình
    venv/bin/python ai_research/train_baselines.py --export           # xuất mô hình sklearn tốt nhất
    venv/bin/python ai_research/train_baselines.py --vihsd-train-cap 2000   # thử giới hạn ViHSD khác

Kết quả: ai_research/results/<run>/metrics.json + report.md
Với --export: ml_models/severity_model_v2.pkl (cùng định dạng bundle với v1, engine tự dùng).

Mọi văn bản đều đi qua ai_engine.services.preprocess.normalize - giống hệt lúc suy luận.
Siêu tham số được chọn trên dev; test chỉ dùng để báo cáo.

Ngưỡng nguy hiểm τ (mục 7.4 - ưu tiên giảm False Negative): chọn trên dev, là τ lớn nhất
sao cho tỷ lệ bỏ sót ca đe dọa/tự hại <= --target-fnr. Khi P(đe dọa)+P(tự hại) >= τ, nhãn
được đổi sang nhãn nguy hiểm. Báo cáo cả quyết định argmax và quyết định có τ, tách theo
nguồn dữ liệu (học đường mô phỏng / ViHSD).
"""
import argparse
import csv
import json
import sys
import time
from datetime import datetime
from pathlib import Path

import joblib
import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(HERE))

from ai_engine.services import keywords  # noqa: E402
from ai_engine.services.labels import (LABEL_CODES, LABEL_DISPLAY, LABEL_TO_ID, SEVERITY,  # noqa: E402
                                       decide_ids)
from ai_engine.services.preprocess import normalize  # noqa: E402
from metrics import evaluate  # noqa: E402

DATA_FILES = [HERE / "data" / "processed" / "synthetic.csv", HERE / "data" / "processed" / "vihsd.csv"]
RESULTS = HERE / "results"
EXPORT = ROOT / "ml_models" / "severity_model_v2.pkl"
K = len(LABEL_CODES)


def load(paths=DATA_FILES, vihsd_train_cap=None, seed=42):
    """Trả về {split: (X, y, source)}. vihsd_train_cap: giới hạn số câu ViHSD mỗi nhãn ở train."""
    rows = []
    for path in paths:
        if Path(path).exists():
            rows += list(csv.DictReader(open(path, encoding="utf-8")))
    if vihsd_train_cap is not None:
        rng = np.random.default_rng(seed)
        keep, by_label = [], {}
        for i, r in enumerate(rows):
            if r["split"] == "train" and r["source"] == "vihsd":
                by_label.setdefault(r["label"], []).append(i)
        drop = set()
        for idx in by_label.values():
            if len(idx) > vihsd_train_cap:
                drop |= set(rng.choice(idx, len(idx) - vihsd_train_cap, replace=False).tolist())
        rows = [r for i, r in enumerate(rows) if i not in drop]
    split = {"train": ([], [], []), "dev": ([], [], []), "test": ([], [], [])}
    for r in rows:
        xs, ys, ss = split[r["split"]]
        xs.append(normalize(r["text"]))
        ys.append(LABEL_TO_ID[r["label"]])
        ss.append(r["source"])
    return {k: (v[0], np.array(v[1]), np.array(v[2])) for k, v in split.items()}


def tune_danger_threshold(proba, y, target_fnr):
    """τ lớn nhất (ít báo động nhầm nhất) mà vẫn giữ tỷ lệ bỏ sót ca nguy hiểm <= target."""
    best = None
    for tau in np.round(np.arange(0.95, 0.04, -0.05), 2):
        m = evaluate(y, proba, decide_ids(proba, tau))
        if m["fnr_dangerous"] <= target_fnr:
            return float(tau)
        best = float(tau)
    return best  # không đạt mục tiêu -> τ nhỏ nhất đã thử


# ------------------------------------------------------------------ models
class KeywordRules:
    """Mốc so sánh không học: ánh xạ nhóm từ khóa của engine sang nhãn."""
    name = "keyword_rules"
    CAT2LABEL = {"self_harm": "self_harm", "violence": "threat", "threat": "threat",
                 "extortion": "threat", "privacy": "cyberbullying", "exclusion": "social_exclusion",
                 "body_shaming": "body_shaming", "insult": "insult"}

    def fit(self, X, y, Xd, yd):
        return {}

    def predict_proba(self, X):
        out = np.full((len(X), K), 0.02)
        for i, text in enumerate(X):
            kw = keywords.detect(text)
            scored = [h for h in kw.highlights if h["category"] in self.CAT2LABEL]
            label = self.CAT2LABEL[max(scored, key=lambda h: h["weight"])["category"]] if scored else "normal"
            out[i, LABEL_TO_ID[label]] = 1.0
        return out / out.sum(axis=1, keepdims=True)


def make_vectorizer():
    from sklearn.feature_extraction.text import TfidfVectorizer
    from sklearn.pipeline import FeatureUnion

    return FeatureUnion([
        # giới hạn số đặc trưng để model gọn (bản không giới hạn ~18MB khi có ViHSD)
        ("word", TfidfVectorizer(ngram_range=(1, 2), min_df=2, max_features=30000, sublinear_tf=True)),
        ("char", TfidfVectorizer(analyzer="char_wb", ngram_range=(2, 5), min_df=3, max_features=60000,
                                 sublinear_tf=True)),
    ])


class SklearnModel:
    exportable = True

    def __init__(self, name, factory, grid):
        self.name, self.factory, self.grid = name, factory, grid

    def fit(self, X, y, Xd, yd):
        from sklearn.metrics import f1_score

        best = None
        for C in self.grid:
            vec = make_vectorizer()
            Xt = vec.fit_transform(X)
            clf = self.factory(C).fit(Xt, y)
            f1 = f1_score(yd, clf.predict(vec.transform(Xd)), average="macro")
            if best is None or f1 > best[0]:
                best = (f1, C, vec, clf)
        _, self.C, self.vectorizer, self.model = best
        return {"C": self.C, "dev_macro_f1": round(best[0], 4)}

    def predict_proba(self, X):
        proba = self.model.predict_proba(self.vectorizer.transform(X))
        full = np.zeros((len(X), K))
        full[:, self.model.classes_] = proba
        return full


def lr_factory(C):
    from sklearn.linear_model import LogisticRegression
    return LogisticRegression(C=C, max_iter=3000, class_weight="balanced")


def svm_factory(C):
    from sklearn.calibration import CalibratedClassifierCV
    from sklearn.svm import LinearSVC
    return CalibratedClassifierCV(LinearSVC(C=C, class_weight="balanced"), cv=3, method="sigmoid")


class BiLSTM:
    """BiLSTM trên âm tiết (tiếng Việt viết tách âm tiết bằng khoảng trắng) + max-pooling."""
    name = "bilstm"

    def __init__(self, epochs=20, seed=42):
        self.epochs, self.seed = epochs, seed

    def _encode(self, texts, max_len=64):
        ids = np.zeros((len(texts), max_len), dtype=np.int64)
        for i, t in enumerate(texts):
            toks = [self.vocab.get(w, 1) for w in t.split()][:max_len]
            ids[i, :len(toks)] = toks
        return ids

    def fit(self, X, y, Xd, yd):
        import torch
        from torch import nn
        from sklearn.metrics import f1_score

        torch.manual_seed(self.seed)
        self.torch = torch
        self.device = "mps" if torch.backends.mps.is_available() else "cpu"
        words = {}
        for t in X:
            for w in t.split():
                words[w] = words.get(w, 0) + 1
        self.vocab = {w: i + 2 for i, w in enumerate(sorted(words))}  # 0 pad, 1 unk

        class Net(nn.Module):
            def __init__(s, V):
                super().__init__()
                s.emb = nn.Embedding(V, 128, padding_idx=0)
                s.lstm = nn.LSTM(128, 128, batch_first=True, bidirectional=True)
                s.drop = nn.Dropout(0.3)
                s.out = nn.Linear(256, K)

            def forward(s, x):
                h, _ = s.lstm(s.emb(x))
                h = h.masked_fill((x == 0).unsqueeze(-1), -1e4).max(dim=1).values
                return s.out(s.drop(h))

        self.net = Net(len(self.vocab) + 2).to(self.device)
        opt = torch.optim.Adam(self.net.parameters(), lr=2e-3)
        counts = np.bincount(y, minlength=K) + 1
        loss_fn = nn.CrossEntropyLoss(weight=torch.tensor(len(y) / (K * counts), dtype=torch.float32,
                                                          device=self.device))
        Xt = torch.tensor(self._encode(X))
        yt = torch.tensor(y)
        rng = np.random.default_rng(self.seed)
        best = (-1, None, 0)
        for epoch in range(self.epochs):
            self.net.train()
            for b in np.array_split(rng.permutation(len(y)), max(1, len(y) // 32)):
                opt.zero_grad()
                loss = loss_fn(self.net(Xt[b].to(self.device)), yt[b].to(self.device))
                loss.backward()
                opt.step()
            f1 = f1_score(yd, self.predict_proba(Xd).argmax(1), average="macro")
            if f1 > best[0]:
                best = (f1, {k: v.detach().clone() for k, v in self.net.state_dict().items()}, epoch + 1)
        self.net.load_state_dict(best[1])
        return {"best_epoch": best[2], "dev_macro_f1": round(best[0], 4), "device": self.device}

    def predict_proba(self, X):
        self.net.eval()
        with self.torch.no_grad():
            logits = self.net(self.torch.tensor(self._encode(X)).to(self.device))
            return self.torch.softmax(logits, dim=-1).cpu().numpy()


def build_models(names):
    registry = {
        "rules": lambda: KeywordRules(),
        "lr": lambda: SklearnModel("tfidf_lr", lr_factory, [0.5, 2, 8, 32]),
        "svm": lambda: SklearnModel("tfidf_svm", svm_factory, [0.1, 0.5, 2]),
        "bilstm": lambda: BiLSTM(),
    }
    return [registry[n]() for n in names]


# ------------------------------------------------------------------ report
def fmt(x):
    return "-" if x != x else f"{x:.3f}"  # nan


def evaluate_all(model, data, tau):
    """Đánh giá dev/test, argmax và có τ, toàn bộ và theo từng nguồn."""
    out = {}
    for split in ("dev", "test"):
        X, y, src = data[split]
        proba = model.predict_proba(X)
        res = {"argmax": evaluate(y, proba), "tau": evaluate(y, proba, decide_ids(proba, tau)), "by_source": {}}
        for s in sorted(set(src)):
            m = src == s
            res["by_source"][s] = {
                "argmax": evaluate(y[m], proba[m]),
                "tau": evaluate(y[m], proba[m], decide_ids(proba[m], tau)),
            }
        out[split] = res
    return out


SOURCE_VI = {"synthetic": "học đường (mô phỏng)", "vihsd": "ViHSD"}


def write_report(run_dir, results, data_info, target_fnr):
    L = [f"# Kết quả baseline - {run_dir.name}", "", data_info, "",
         f"τ = ngưỡng nguy hiểm chọn trên dev để tỷ lệ bỏ sót ca đe dọa/tự hại <= {target_fnr:.2f}. "
         "FNR = tỷ lệ bỏ sót ca nguy hiểm; FPR = tỷ lệ ca không nguy hiểm bị báo là nguy hiểm.", "",
         "## Tổng hợp trên test (quyết định có τ)", "",
         "| Mô hình | τ | Accuracy | Macro-F1 | AUROC | FNR nguy hiểm | FPR nguy hiểm | ECE | AUROC có hại (T) | Train (s) |",
         "|---|---|---|---|---|---|---|---|---|---|"]
    for name, r in results.items():
        m, a = r["test"]["tau"], r["test"]["argmax"]
        L.append(f"| {name} | {r['tau']:.2f} | {fmt(m['accuracy'])} | {fmt(m['macro_f1'])} | {fmt(a['macro_auroc'])} | "
                 f"{fmt(m['fnr_dangerous'])} | {fmt(m['fpr_dangerous'])} | {fmt(a['ece'])} | "
                 f"{fmt(a['harmful_auroc_T'])} | {r['train_seconds']:.1f} |")

    L += ["", "## Theo nguồn dữ liệu (test): argmax → có τ", "",
          "| Mô hình | Nguồn | Macro-F1 | FNR nguy hiểm | FPR nguy hiểm | Recall đe dọa | Recall tự hại | Recall bình thường |",
          "|---|---|---|---|---|---|---|---|"]
    for name, r in results.items():
        for s, v in r["test"]["by_source"].items():
            a, t = v["argmax"], v["tau"]

            def pair(key, sub=None):
                fa = a["per_class"][sub]["recall"] if sub else a[key]
                ft = t["per_class"][sub]["recall"] if sub else t[key]
                if sub and not a["per_class"][sub]["support"]:
                    return "-"
                return f"{fmt(fa)} → {fmt(ft)}"
            L.append(f"| {name} | {SOURCE_VI.get(s, s)} | {pair('macro_f1')} | {pair('fnr_dangerous')} | "
                     f"{pair('fpr_dangerous')} | {pair(None, 'threat')} | {pair(None, 'self_harm')} | "
                     f"{pair(None, 'normal')} |")

    for name, r in results.items():
        t = r["test"]["tau"]
        L += ["", f"## {name}", "", f"Tham số chọn trên dev: `{json.dumps(r['fit_info'], ensure_ascii=False)}`, τ = {r['tau']:.2f}",
              "", "| Nhãn | Precision | Recall | F1 | Support |", "|---|---|---|---|---|"]
        for c in LABEL_CODES:
            pc = t["per_class"][c]
            L.append(f"| {LABEL_DISPLAY[c]} | {fmt(pc['precision'])} | {fmt(pc['recall'])} | {fmt(pc['f1'])} | {pc['support']} |")
        L += ["", "Ma trận nhầm lẫn có τ (hàng = thật, cột = dự đoán, thứ tự như bảng trên):", "", "```"]
        L += [" ".join(f"{v:4d}" for v in row) for row in t["confusion_matrix"]]
        L.append("```")
    (run_dir / "report.md").write_text("\n".join(L) + "\n", encoding="utf-8")


def export(model, r, data_info):
    m = r["test"]["tau"]
    bundle = {
        "vectorizer": model.vectorizer,
        "model": model.model,
        "label_map": dict(enumerate(LABEL_CODES)),
        "label_display": LABEL_DISPLAY,
        "severity_weights": {i: SEVERITY[c] for i, c in enumerate(LABEL_CODES)},
        "danger_threshold": r["tau"],
        "version": f"svps-severity-v2-{model.name}",
        "trained_at": datetime.now().isoformat(timespec="seconds"),
        "data_info": data_info,
        "test_metrics": {k: m[k] for k in ("accuracy", "macro_f1", "fnr_dangerous", "fpr_dangerous")},
    }
    joblib.dump(bundle, EXPORT, compress=3)
    return bundle["version"]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--models", nargs="+", default=["rules", "lr", "svm", "bilstm"],
                    choices=["rules", "lr", "svm", "bilstm"])
    ap.add_argument("--data", nargs="+", default=[str(p) for p in DATA_FILES])
    ap.add_argument("--vihsd-train-cap", type=int, default=1000,
                    help="Giới hạn số câu ViHSD mỗi nhãn ở train (mặc định 1000 - cân bằng nhất khi thử "
                         "500/1000/2000/3000); 0 = không giới hạn")
    ap.add_argument("--target-fnr", type=float, default=0.10,
                    help="Tỷ lệ bỏ sót ca nguy hiểm tối đa trên dev khi chọn τ")
    ap.add_argument("--export", action="store_true",
                    help="Xuất mô hình sklearn có macro-F1 (có τ) trên DEV cao nhất ra ml_models/severity_model_v2.pkl")
    args = ap.parse_args()

    cap = args.vihsd_train_cap or None
    data = load(args.data, cap)
    (Xtr, ytr, str_), (Xd, yd, _), (Xte, yte, _) = data["train"], data["dev"], data["test"]
    n_vihsd = int((str_ == "vihsd").sum())
    data_info = (f"Dữ liệu: {', '.join(f'`{Path(p).name}`' for p in args.data if Path(p).exists())} - "
                 f"train={len(ytr)} (ViHSD {n_vihsd}{f', giới hạn {cap}/nhãn' if cap and n_vihsd else ''}), "
                 f"dev={len(yd)}, test={len(yte)}. Dữ liệu mô phỏng chia theo họ mẫu câu để tránh rò rỉ.")
    print(data_info)

    run_dir = RESULTS / datetime.now().strftime("%Y%m%d-%H%M%S")
    run_dir.mkdir(parents=True, exist_ok=True)
    results, fitted = {}, {}
    for model in build_models(args.models):
        t0 = time.time()
        info = model.fit(Xtr, ytr, Xd, yd)
        secs = time.time() - t0
        tau = tune_danger_threshold(model.predict_proba(Xd), yd, args.target_fnr)
        ev = evaluate_all(model, data, tau)
        results[model.name] = {"fit_info": info, "train_seconds": secs, "tau": tau, **ev}
        fitted[model.name] = model
        t, a = ev["test"]["tau"], ev["test"]["argmax"]
        print(f"{model.name:14s} τ={tau:.2f} | test F1 {a['macro_f1']:.3f}→{t['macro_f1']:.3f} "
              f"FNR_nguy_hiểm {a['fnr_dangerous']:.3f}→{t['fnr_dangerous']:.3f} "
              f"FPR_nguy_hiểm {a['fpr_dangerous']:.3f}→{t['fpr_dangerous']:.3f} ({secs:.1f}s)")

    (run_dir / "metrics.json").write_text(json.dumps(results, ensure_ascii=False, indent=2), encoding="utf-8")
    write_report(run_dir, results, data_info, args.target_fnr)
    print(f"Báo cáo: {run_dir.relative_to(ROOT)}/report.md")

    if args.export:
        candidates = [n for n, m in fitted.items() if getattr(m, "exportable", False)]
        if not candidates:
            print("Không có mô hình sklearn để xuất (cần --models lr hoặc svm).")
            return
        best = max(candidates, key=lambda n: results[n]["dev"]["tau"]["macro_f1"])
        version = export(fitted[best], results[best], data_info)
        size = EXPORT.stat().st_size / 1e6
        print(f"Đã xuất {best} (τ={results[best]['tau']:.2f}) -> {EXPORT.relative_to(ROOT)} ({version}, {size:.1f}MB)")


if __name__ == "__main__":
    main()
