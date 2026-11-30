#!/bin/bash
# ==============================================================================
# Script Name   : deploy-dev.sh
# Target Env    : Development (Dev)
# Author        : Ha Thuc Quoc Hung (harry-leon)
# Description   : Kịch bản tự động hóa Pull mã nguồn, biên dịch Fail-Fast,
#                 giải phóng port, cấp quyền Least Privilege và khởi chạy ngầm
#                 dịch vụ Java Spring Boot (QuickBite Microservices).
# ==============================================================================

# Thiết lập mã màu ANSI phục vụ trực quan hóa log trên console
CLR_RESET="\033[0m"
CLR_RED="\033[0;31m"
CLR_GREEN="\033[0;32m"
CLR_YELLOW="\033[0;33m"
CLR_CYAN="\033[0;36m"
CLR_BOLD="\033[1m"

log_info()    { echo -e "${CLR_CYAN}[INFO] $(date +'%Y-%m-%d %H:%M:%S') - $1${CLR_RESET}"; }
log_success() { echo -e "${CLR_GREEN}[SUCCESS] $(date +'%Y-%m-%d %H:%M:%S') - $1${CLR_RESET}"; }
log_warn()    { echo -e "${CLR_YELLOW}[WARN] $(date +'%Y-%m-%d %H:%M:%S') - $1${CLR_RESET}"; }
log_error()   { echo -e "${CLR_RED}${CLR_BOLD}[ERROR] $(date +'%Y-%m-%d %H:%M:%S') - $1${CLR_RESET}" >&2; }

echo -e "${CLR_CYAN}==================================================================${CLR_RESET}"
echo -e "${CLR_CYAN}    QUICKBITE MICROSERVICES - DEVELOPMENT DEPLOYMENT AUTOMATION   ${CLR_RESET}"
echo -e "${CLR_CYAN}==================================================================${CLR_RESET}"

# 1. Kiểm tra tham số đầu vào
SERVICE_PARAM="$1"

if [ -z "$SERVICE_PARAM" ]; then
    log_error "Thiếu tham số tên dịch vụ cần triển khai!"
    echo -e "Cú pháp: sudo $0 <service_name>"
    echo -e "Ví dụ  : sudo $0 user"
    exit 1
fi

# 2. Định tuyến cấu hình dịch vụ theo tham số
case "$SERVICE_PARAM" in
    user)
        SERVICE_NAME="User Service"
        SERVICE_PORT=8080
        TARGET_DIR="/opt/quickbite/dev/user-service"
        RUN_USER="user-svc"
        RUN_GROUP="quickbite-apps"
        ;;
    *)
        log_error "Dịch vụ '$SERVICE_PARAM' không hợp lệ hoặc chưa được hỗ trợ."
        echo -e "Danh sách dịch vụ khả dụng: [user]"
        exit 1
        ;;
esac

log_info "Khởi tạo tiến trình triển khai cho: ${CLR_BOLD}$SERVICE_NAME${CLR_RESET}"
log_info "Thông số: Port: $SERVICE_PORT | Target Dir: $TARGET_DIR | Run User: $RUN_USER"

# Đảm bảo người chạy có quyền quản trị để chown và kill tiến trình
if [ "$(id -u)" -ne 0 ]; then
    log_error "Script yêu cầu quyền root/sudo để thao tác phân quyền và quản trị tiến trình."
    exit 1
fi

# 3. Cập nhật mã nguồn mới nhất từ Git
log_info "Bước 1/6: Kiểm tra và cập nhật mã nguồn (git pull)..."
if [ -d ".git" ]; then
    CURRENT_BRANCH=$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo "master")
    log_info "Đang đồng bộ từ nhánh: $CURRENT_BRANCH"
    git pull origin "$CURRENT_BRANCH" || {
        log_warn "Cảnh báo: Lệnh git pull không hoàn thành (có thể do offline hoặc detached HEAD). Tiếp tục quy trình với mã nguồn hiện tại."
    }
else
    log_warn "Không phát hiện thư mục .git tại $(pwd). Bỏ qua bước git pull."
fi

# 4. Kiểm tra công cụ biên dịch Gradle Wrapper
if [ ! -f "./gradlew" ]; then
    log_error "Không tìm thấy Gradle Wrapper (./gradlew). Vui lòng đảm bảo script được đặt tại thư mục dự án."
    exit 1
fi
chmod +x ./gradlew

# 5. Biên dịch mã nguồn với cơ chế FAIL-FAST
log_info "Bước 2/6: Biên dịch mã nguồn và đóng gói (./gradlew clean bootJar)..."
./gradlew clean bootJar
BUILD_RESULT=$?

# Kiểm tra mã lỗi ($?)
if [ $BUILD_RESULT -ne 0 ]; then
    echo -e "${CLR_RED}==================================================================${CLR_RESET}"
    log_error "BIÊN DỊCH THẤT BẠI (Gradle Exit Code: $BUILD_RESULT)!"
    log_error "PHÁT HIỆN LỖI MÃ NGUỒN. KÍCH HOẠT CƠ CHẾ FAIL-FAST: DỪNG SCRIPT NGAY LẬP TỨC!"
    echo -e "${CLR_RED}==================================================================${CLR_RESET}"
    exit $BUILD_RESULT
fi
log_success "Biên dịch và đóng gói thành công!"

# Xác định file .jar vừa được đóng gói
JAR_PATH=$(ls -t build/libs/*.jar 2>/dev/null | grep -v "plain" | head -n 1)
if [ -z "$JAR_PATH" ] || [ ! -f "$JAR_PATH" ]; then
    log_error "Không tìm thấy file artifact .jar hợp lệ trong thư mục build/libs/!"
    exit 1
fi
log_info "Tìm thấy artifact: $JAR_PATH"

# 6. Dọn dẹp tiến trình cũ giải phóng cổng 8080
log_info "Bước 3/6: Kiểm tra tiến trình đang chiếm dụng cổng $SERVICE_PORT..."
PID_ON_PORT=$(lsof -ti :$SERVICE_PORT 2>/dev/null || fuser $SERVICE_PORT/tcp 2>/dev/null | tr -d ' ' || ss -lptn "sport = :$SERVICE_PORT" 2>/dev/null | grep -Po 'pid=\K\d+')

if [ -n "$PID_ON_PORT" ]; then
    log_warn "Phát hiện tiến trình đang chạy tại cổng $SERVICE_PORT (PID: $PID_ON_PORT). Thực thi kill -9..."
    kill -9 $PID_ON_PORT 2>/dev/null || true
    sleep 2
    log_success "Đã giải phóng thành công cổng $SERVICE_PORT."
else
    log_info "Cổng $SERVICE_PORT đang ở trạng thái rảnh. Không cần tắt tiến trình cũ."
fi

# 7. Chuẩn bị thư mục đích và sao chép Artifact
log_info "Bước 4/6: Sao chép artifact vào thư mục đích $TARGET_DIR..."
mkdir -p "$TARGET_DIR"
cp "$JAR_PATH" "$TARGET_DIR/app.jar"

# 8. Phân quyền sở hữu (Least Privilege)
log_info "Bước 5/6: Thiết lập quyền sở hữu và bảo mật 750..."
chown -R "$RUN_USER:$RUN_GROUP" "$TARGET_DIR"
chmod 750 "$TARGET_DIR"
chmod 550 "$TARGET_DIR/app.jar"
log_success "Đã phân quyền sở hữu cho $RUN_USER:$RUN_GROUP và quyền truy cập bảo mật."

# 9. Khởi chạy ngầm ứng dụng dưới danh nghĩa System User (nohup)
log_info "Bước 6/6: Khởi chạy ngầm ứng dụng bằng nohup dưới danh nghĩa user $RUN_USER..."
APP_LOG="$TARGET_DIR/app.log"

# Sử dụng runuser hoặc su để chạy dưới danh nghĩa user-svc (không dùng root)
if command -v runuser >/dev/null 2>&1; then
    runuser -u "$RUN_USER" -- nohup java -jar "$TARGET_DIR/app.jar" > "$APP_LOG" 2>&1 &
    APP_PID=$!
else
    su -s /bin/bash "$RUN_USER" -c "nohup java -jar '$TARGET_DIR/app.jar' > '$APP_LOG' 2>&1 &"
    APP_PID=$!
fi

log_success "=================================================================="
log_success "TRIỂN KHAI DỊCH VỤ [$SERVICE_NAME] THÀNH CÔNG!"
log_success "Ứng dụng đang chạy ngầm với PID: $APP_PID"
log_success "Cổng dịch vụ: $SERVICE_PORT | Nhật ký log: $APP_LOG"
log_success "=================================================================="
