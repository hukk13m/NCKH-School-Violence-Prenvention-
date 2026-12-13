# Build bản web cho Django phục vụ (http://127.0.0.1:8000).
# --no-web-resources-cdn: đóng gói CanvasKit vào build/web thay vì tải từ máy chủ Google,
# để trang mở nhanh và vẫn chạy khi không có internet. Luôn build bằng file này.
Set-Location $PSScriptRoot
flutter build web --release --no-web-resources-cdn
