# 📘 TÀI LIỆU THỰC HÀNH & BÁO CÁO LAB: QUẢN TRỊ LINUX & TỰ ĐỘNG HÓA DEPLOYMENT
## Chủ Đề: Quản Trị Phân Quyền Least Privilege, Xây Dựng Shell Script Fail-Fast & Chẩn Đoán Mạng

> **Môn học:** Quản trị Hệ thống & Triển khai Linux / DevOps  
> **Phiên học:** Bài Tập Thực Hành Tổng Hợp - Session 01 (`Devops-BTTH-Ss01`)  
> **Repository:** [Devops-BTTH-Ss01](https://github.com/harry-leon/Devops-BTTH-Ss01)  
> **Người thực hiện:** Hà Thúc Quốc Hùng  
> **Môi trường thực nghiệm:** Ubuntu 22.04 LTS (WSL 2 trên Windows 11)  
> **Dịch vụ triển khai:** QuickBite Microservices (`user-service`)

---

## 📑 MỤC LỤC
1. [Mục Tiêu Bài Thực Hành](#1-mục-tiêu-bài-thực-hành)
2. [Bối Cảnh Dự Án & Lý Thuyết Nền Tảng](#2-bối-cảnh-dự-án--lý-thuyết-nền-tảng)
3. [Nhiệm Vụ 1: Quản Trị Hệ Thống & Phân Quyền Bảo Mật](#3-nhiệm-vụ-1-quản-trị-hệ-thống--phân-quyền-bảo-mật)
4. [Nhiệm Vụ 2: Quản Lý Mã Nguồn Git & Biên Dịch Thủ Công](#4-nhiệm-vụ-2-quản-lý-mã-nguồn-git--biên-dịch-thủ-công)
5. [Nhiệm Vụ 3: Kịch Bản Triển Khai Tự Động Hóa (`deploy-dev.sh`)](#5-nhiệm-vụ-3-kịch-bản-triển-khai-tự-động-hóa-deploy-devsh)
6. [Nhiệm Vụ 4: Vận Hành & Chẩn Đoán Mạng](#6-nhiệm-vụ-4-vận-hành--chẩn-đoán-mạng)
7. [Bằng Chứng Thực Nghiệm & Ảnh Chụp Màn Hình](#7-bằng-chứng-thực-nghiệm--ảnh-chụp-màn-hình)
8. [Cấu Trúc Thư Mục Nộp Bài](#8-cấu-trúc-thư-mục-nộp-bài)
9. [Góc Mở Rộng & Câu Hỏi Phỏng Vấn DevOps](#9-góc-mở-rộng--câu-hỏi-phỏng-vấn-devops)

---

## 1. Mục Tiêu Bài Thực Hành

Sau khi hoàn thành bài lab này, học viên đạt được các kỹ năng chuyên môn:
- **Quản lý mã nguồn:** Vận dụng Git để clone, branch và cập nhật mã nguồn ứng dụng phân tán.
- **Bảo mật hệ thống (Linux Security):** Thiết lập tài khoản dịch vụ (System Account) cô lập không có login shell, tuân thủ nguyên tắc đặc quyền tối thiểu (*Principle of Least Privilege - PoLP*) và phân quyền thư mục `750`.
- **Tự động hóa triển khai (Automation):** Thiết kế Shell Script chuẩn POSIX có cơ chế dừng khẩn cấp (**Fail-Fast**) khi biên dịch lỗi, tự động giải phóng socket port và quản lý tiến trình nền bằng `nohup`.
- **Chẩn đoán mạng (Network Diagnostics):** Vận dụng công cụ socket hiện đại `ss` và `curl` để kiểm tra trạng thái tiến trình web lắng nghe tại cổng 8080.

---

## 2. Bối Cảnh Dự Án & Lý Thuyết Nền Tảng

### 2.1. Kiến trúc hệ thống QuickBite
Hệ thống thương mại QuickBite vận hành theo mô hình kiến trúc Microservices. Trong đó, **User Service** chịu trách nhiệm xác thực danh tính, quản lý hồ sơ và phân quyền người dùng, chạy tại cổng mặc định `8080`.

### 2.2. Cơ chế Fail-Fast trong CI/CD
Trong vòng đời triển khai liên tục (Continuous Deployment), nếu bước đóng gói phần mềm gặp lỗi mã nguồn (syntax error, broken dependencies) mà script vẫn tiếp tục các bước sau:
- Script sẽ tắt nhầm tiến trình đang chạy ổn định của phiên bản cũ.
- Sao chép file `.jar` rác hoặc file cũ vào thư mục chạy.
- Kết quả là dịch vụ bị downtime hoàn toàn (sập production).
Do đó, cơ chế **Fail-Fast** bắt buộc script phải kiểm tra biến `$?` ngay sau lệnh `./gradlew clean bootJar` và lập tức dừng lại nếu mã lỗi khác `0`.

---

## 3. Nhiệm Vụ 1: Quản Trị Hệ Thống & Phân Quyền Bảo Mật

### 3.1. Thiết lập System User & Group
```bash
# 1. Tạo nhóm quickbite-apps
sudo groupadd -r quickbite-apps

# 2. Tạo System User không có home và shell bị vô hiệu hóa
sudo useradd -r -M -g quickbite-apps -s /usr/sbin/nologin -c "QuickBite User Service Runner" user-svc
```

### 3.2. Cấu trúc thư mục FHS và phân quyền 750
```bash
# 3. Tạo thư mục môi trường Dev
sudo mkdir -p /opt/quickbite/dev/user-service

# 4. Gán quyền sở hữu
sudo chown -R user-svc:quickbite-apps /opt/quickbite/dev/user-service

# 5. Phân quyền truy cập 750 (drwxr-x---)
sudo chmod 750 /opt/quickbite/dev/user-service
```

---

## 4. Nhiệm Vụ 2: Quản Lý Mã Nguồn Git & Biên Dịch Thủ Công

```bash
# Khởi tạo workspace và clone mã nguồn
mkdir -p ~/workspace && cd ~/workspace
git clone https://github.com/harry-leon/quickbite-user-service.git
cd quickbite-user-service

# Cấp quyền thực thi cho gradle wrapper và build thử nghiệm
chmod +x gradlew
./gradlew clean bootJar

# Kiểm tra file artifact đã được sinh ra
ls -lh build/libs/*.jar
```

---

## 5. Nhiệm Vụ 3: Kịch Bản Triển Khai Tự Động Hóa (`deploy-dev.sh`)

Toàn bộ logic nghiệp vụ được tích hợp trong file `deploy-dev.sh`:
- Nhận diện tham số dịch vụ: `user` $\rightarrow$ cổng 8080, thư mục `/opt/quickbite/dev/user-service`, user `user-svc`.
- Cập nhật code: `git pull`.
- Biên dịch fail-fast: Kiểm tra `$?`, in log màu đỏ và dừng nếu có lỗi.
- Quản lý tiến trình: Dùng `kill -9` để giải phóng cổng 8080 nếu đang có process chiếm dụng.
- Đổi quyền sở hữu cho file `.jar` và chạy ngầm bằng `nohup runuser -u user-svc`.

---

## 6. Nhiệm Vụ 4: Vận Hành & Chẩn Đoán Mạng

```bash
# Thực thi kịch bản triển khai
sudo ./deploy-dev.sh user

# Chờ 10 giây để Spring Boot hoàn tất khởi tạo context
sleep 10

# Chẩn đoán cổng mạng với ss
ss -tulpn | grep 8080

# Gửi yêu cầu HTTP kiểm tra web server
curl -I http://localhost:8080/
```

---

## 7. Bằng Chứng Thực Nghiệm & Ảnh Chụp Màn Hình

### 7.1. Ảnh 1: Quá Trình Triển Khai Thành Công (`deploy_success.png`)
Hiển thị rõ ràng chu trình pull code, build thành công với Gradle, giải phóng port 8080 và khởi chạy ngầm ứng dụng dưới quyền `user-svc`:

![Deploy Success](deploy_success.png)

---

### 7.2. Ảnh 2: Kích Hoạt Cơ Chế Dừng Khẩn Cấp Fail-Fast (`deploy_fail_fast.png`)
Khi cố tình tạo lỗi cú pháp trong mã nguồn Java, Gradle dừng với exit code `1`. Script lập tức phát hiện mã lỗi `$? != 0`, in thông báo màu đỏ cảnh báo và thoát ngay lập tức:

![Deploy Fail Fast](deploy_fail_fast.png)

---

### 7.3. Ảnh 3: Chẩn Đoán Trạng Thái Lắng Nghe Cổng 8080 (`port_listen_ss.png`)
Sử dụng lệnh `ss -tulpn | grep 8080` chứng minh cổng 8080 đang ở trạng thái `LISTEN` bởi tiến trình `java`, và lệnh `ps aux` xác nhận tiến trình được thực thi bởi System User `user-svc`:

![Port Listen ss](port_listen_ss.png)

---

## 8. Cấu Trúc Thư Mục Nộp Bài

Dự án được chuẩn hóa tối giản trực tiếp tại thư mục gốc của repository:

```text
.
├── README.md              # Báo cáo thực hành & tài liệu học tập chuẩn FHS
├── report_session01.md    # Nhật ký chi tiết các câu lệnh Linux ở Nhiệm vụ 1
├── deploy-dev.sh          # Kịch bản Shell Script tự động hóa triển khai
├── deploy_success.png     # Ảnh minh chứng chạy deploy thành công
├── deploy_fail_fast.png   # Ảnh minh chứng cơ chế dừng khẩn cấp Fail-Fast
└── port_listen_ss.png     # Ảnh minh chứng chẩn đoán cổng mạng qua lệnh ss
```

---

## 9. Góc Mở Rộng & Câu Hỏi Phỏng Vấn DevOps

> [!TIP]
> **Câu hỏi 1: Sự khác biệt cốt lõi giữa `ss` và `netstat` trong quản trị mạng Linux hiện đại là gì?**  
> `netstat` (thuộc gói `net-tools`) đọc thông tin kết nối mạng bằng cách parse trực tiếp các file văn bản trong hệ thống tệp ảo `/proc/net/`. Khi hệ thống có hàng chục ngàn kết nối đồng thời, việc đọc `/proc` gây chậm và tốn tài nguyên CPU.  
> Ngược lại, `ss` (Socket Statistics, thuộc gói `iproute2`) sử dụng giao thức **Netlink kernel interface** để truy vấn trực tiếp từ không gian nhân (kernel space), cho tốc độ phản hồi nhanh hơn gấp nhiều lần và cung cấp chi tiết sâu hơn về TCP buffer, congestion window.

> [!NOTE]
> **Câu hỏi 2: Tại sao phải sử dụng `runuser` hoặc `su -s /bin/bash user-svc` khi tài khoản đã bị khóa shell `/usr/sbin/nologin`?**  
> Khi tài khoản có shell `/usr/sbin/nologin`, ta không thể đăng nhập trực tiếp qua SSH hoặc lệnh `su user-svc`. Tuy nhiên, người quản trị `root` vẫn có thể mượn danh nghĩa tài khoản đó để chạy tiến trình bằng cách chỉ định tường minh shell tạm thời (`-s /bin/bash`) hoặc sử dụng công cụ `runuser -u user-svc -- <command>`. Điều này vừa đảm bảo an toàn tuyệt đối (không ai đăng nhập được từ bên ngoài), vừa cho phép hệ điều hành phân quyền tiến trình chính xác.
