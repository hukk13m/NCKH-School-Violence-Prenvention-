"""
Tải ViHSD (UIT-NLP, giấy phép MIT, chỉ dùng cho nghiên cứu) từ HuggingFace.

Repo uitnlp/vihsd bị "gated": cần
  1. Đăng nhập https://huggingface.co và bấm đồng ý điều khoản tại
     https://huggingface.co/datasets/uitnlp/vihsd
  2. Tạo access token (quyền Read) và đăng nhập trên máy:
         venv/bin/huggingface-cli login      (hoặc: export HF_TOKEN=...)
  3. Chạy: venv/bin/python ai_research/download_vihsd.py

Dữ liệu tải về nằm trong ai_research/data/raw/vihsd/ (đã gitignore - không commit lại dữ liệu gốc).
Trích dẫn: Luu et al., "A Large-scale Dataset for Hate Speech Detection on Vietnamese
Social Media Texts", 2021.
"""
from pathlib import Path

from huggingface_hub import hf_hub_download

OUT = Path(__file__).resolve().parent / "data" / "raw" / "vihsd"

if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for name in ("train.csv", "dev.csv", "test.csv"):
        path = hf_hub_download("uitnlp/vihsd", name, repo_type="dataset", local_dir=str(OUT))
        print("Đã tải", path)
