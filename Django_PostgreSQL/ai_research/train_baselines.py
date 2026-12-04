"""
Huấn luyện và so sánh các baseline (mục 7.3): luật từ khóa, TF-IDF + LR, TF-IDF + SVM, BiLSTM.

    cd Django_PostgreSQL
    venv/bin/python ai_research/build_dataset.py
    venv/bin/python ai_research/train_baselines.py                    # tất cả mô hình
    venv/bin/python ai_research/train_baselines.py --models lr svm    # chọn mô hình
    venv/bin/python ai_research/train_baselines.py --export           # xuất mô hình sklearn tốt nhất

Kết quả: ai_research/results/<run>/metrics.json + report.md
Với --export: ml_models/severity_model_v2.pkl (cùng định dạng bundle với v1, engine tự dùng).

Mọi văn bản đều đi qua ai_engine.services.preprocess.normalize - giống hệt lúc suy luận.
Siêu tham số được chọn trên dev; test chỉ dùng để báo cáo.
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
from ai_engine.services.labels import LABEL_CODES, LABEL_DISPLAY, LABEL_TO_ID, SEVERITY  # noqa: E402
from ai_engine.services.preprocess import normalize  # noqa: E402
from metrics import evaluate  # noqa: E402

DATA = HERE / "data" / "processed" / "dataset.csv"
RESULTS = HERE / "results"
EXPORT = ROOT / "ml_models" / "severity_model_v2.pkl"
K = len(LABEL_CODES)


def load(path=DATA):
    split = {"train": ([], []), "dev": ([], []), "test": ([], [])}
    with open(path, encoding="utf-8") as f:
        for r in csv.DictReader(f):
            xs, ys = split[r["split"]]
            xs.append(normalize(r["text"]))
            ys.append(LABEL_TO_ID[r["label"]])
    return {k: (v[0], np.array(v[1])) for k, v in split.items()}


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
        ("word", TfidfVectorizer(ngram_range=(1, 2), min_df=1, sublinear_tf=True)),
        ("char", TfidfVectorizer(analyzer="char_wb", ngram_range=(2, 5), min_df=2, sublinear_tf=True)),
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


def write_report(run_dir, results, data_info):
    lines = [f"# Kết quả baseline - {run_dir.name}", "", data_info, "",
             "| Mô hình | Accuracy | Macro-F1 | AUROC | AUPRC | FNR nguy hiểm | ECE | AUROC có hại (T) | Train (s) |",
             "|---|---|---|---|---|---|---|---|---|"]
    for name, r in results.items():
        m = r["test"]
        lines.append(f"| {name} | {fmt(m['accuracy'])} | {fmt(m['macro_f1'])} | {fmt(m['macro_auroc'])} | "
                     f"{fmt(m['macro_auprc'])} | {fmt(m['fnr_dangerous'])} | {fmt(m['ece'])} | "
                     f"{fmt(m['harmful_auroc_T'])} | {r['train_seconds']:.1f} |")
    for name, r in results.items():
        lines += ["", f"## {name}", "", f"Tham số chọn trên dev: `{json.dumps(r['fit_info'], ensure_ascii=False)}`",
                  "", "| Nhãn | Precision | Recall | F1 | Support |", "|---|---|---|---|---|"]
        for c in LABEL_CODES:
            pc = r["test"]["per_class"][c]
            lines.append(f"| {LABEL_DISPLAY[c]} | {fmt(pc['precision'])} | {fmt(pc['recall'])} | "
                         f"{fmt(pc['f1'])} | {pc['support']} |")
        lines += ["", "Ma trận nhầm lẫn (hàng = thật, cột = dự đoán, thứ tự như bảng trên):", "", "```"]
        lines += [" ".join(f"{v:4d}" for v in row) for row in r["test"]["confusion_matrix"]]
        lines.append("```")
    (run_dir / "report.md").write_text("\n".join(lines) + "\n", encoding="utf-8")


def export(model, metrics, data_info):
    bundle = {
        "vectorizer": model.vectorizer,
        "model": model.model,
        "label_map": dict(enumerate(LABEL_CODES)),
        "label_display": LABEL_DISPLAY,
        "severity_weights": {i: SEVERITY[c] for i, c in enumerate(LABEL_CODES)},
        "version": f"svps-severity-v2-{model.name}",
        "trained_at": datetime.now().isoformat(timespec="seconds"),
        "data_info": data_info,
        "test_metrics": {k: metrics[k] for k in ("accuracy", "macro_f1", "macro_auroc", "fnr_dangerous", "ece")},
    }
    joblib.dump(bundle, EXPORT)
    return bundle["version"]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--models", nargs="+", default=["rules", "lr", "svm", "bilstm"],
                    choices=["rules", "lr", "svm", "bilstm"])
    ap.add_argument("--data", default=str(DATA))
    ap.add_argument("--export", action="store_true",
                    help="Xuất mô hình sklearn có macro-F1 trên DEV cao nhất ra ml_models/severity_model_v2.pkl")
    args = ap.parse_args()

    data = load(args.data)
    (Xtr, ytr), (Xd, yd), (Xte, yte) = data["train"], data["dev"], data["test"]
    data_info = (f"Dữ liệu: `{Path(args.data).name}` - train={len(ytr)}, dev={len(yd)}, test={len(yte)}. "
                 f"Chia theo họ mẫu câu (template) để tránh rò rỉ.")
    print(data_info)

    run_dir = RESULTS / datetime.now().strftime("%Y%m%d-%H%M%S")
    run_dir.mkdir(parents=True, exist_ok=True)
    results, fitted = {}, {}
    for model in build_models(args.models):
        t0 = time.time()
        info = model.fit(Xtr, ytr, Xd, yd)
        secs = time.time() - t0
        dev_m = evaluate(yd, model.predict_proba(Xd))
        test_m = evaluate(yte, model.predict_proba(Xte))
        results[model.name] = {"fit_info": info, "train_seconds": secs, "dev": dev_m, "test": test_m}
        fitted[model.name] = model
        print(f"{model.name:14s} dev F1={dev_m['macro_f1']:.3f} | test acc={test_m['accuracy']:.3f} "
              f"F1={test_m['macro_f1']:.3f} FNR_nguy_hiểm={test_m['fnr_dangerous']:.3f} "
              f"ECE={test_m['ece']:.3f} ({secs:.1f}s)")

    (run_dir / "metrics.json").write_text(json.dumps(results, ensure_ascii=False, indent=2), encoding="utf-8")
    write_report(run_dir, results, data_info)
    print(f"Báo cáo: {run_dir.relative_to(ROOT)}/report.md")

    if args.export:
        candidates = [n for n, m in fitted.items() if getattr(m, "exportable", False)]
        if not candidates:
            print("Không có mô hình sklearn để xuất (cần --models lr hoặc svm).")
            return
        best = max(candidates, key=lambda n: results[n]["dev"]["macro_f1"])
        version = export(fitted[best], results[best]["test"], data_info)
        print(f"Đã xuất {best} -> {EXPORT.relative_to(ROOT)} ({version})")


if __name__ == "__main__":
    main()
