# BÁO CÁO THỰC HÀNH DEVOPS - BUỔI 01
## Quản trị Phân quyền Hệ thống, Tự động hóa Triển khai & Chẩn đoán Mạng

> **Học viên:** Hà Thúc Quốc Hùng  
> **Mã sinh viên / Account:** harry-leon  
> **Repository:** [Devops-Ss02-Ex01](https://github.com/harry-leon/Devops-Ss02-Ex01)  
> **Môi trường thực nghiệm:** Ubuntu 22.04 LTS (WSL2 Linux Kernel)  
> **Dự án triển khai:** QuickBite Microservices (`user-service`)

---

## I. TỔNG HỢP CÂU LỆNH LINUX SỬ DỤNG Ở NHIỆM VỤ 1

Nhiệm vụ 1 yêu cầu thiết lập hệ điều hành, tạo người dùng/nhóm chuyên trách và cấu hình không gian lưu trữ bảo mật cho môi trường Development theo nguyên tắc đặc quyền tối thiểu (**Principle of Least Privilege - PoLP**).

### 1. Bảng tổng hợp câu lệnh chi tiết

| STT | Câu lệnh thực thi | Mục đích & Giải thích kỹ thuật |
| :---: | :--- | :--- |
| **1** | `sudo groupadd -r quickbite-apps` | Tạo nhóm người dùng hệ thống (`-r` / `--system`) tên `quickbite-apps` với GID < 1000. |
| **2** | `sudo useradd -r -M -g quickbite-apps -s /usr/sbin/nologin -c "QuickBite User Service Runner" user-svc` | Tạo System User `user-svc` thuộc nhóm `quickbite-apps`, không tạo thư mục home (`-M`), khóa shell đăng nhập interactive (`-s /usr/sbin/nologin`). |
| **3** | `sudo mkdir -p /opt/quickbite/dev/user-service` | Khởi tạo cấu trúc cây thư mục ứng dụng theo chuẩn FHS tại `/opt`, tham số `-p` tạo toàn bộ thư mục cha nếu chưa có. |
| **4** | `sudo chown -R user-svc:quickbite-apps /opt/quickbite/dev/user-service` | Chuyển quyền sở hữu (Ownership) thư mục cho người dùng `user-svc` và nhóm `quickbite-apps` một cách đệ quy (`-R`). |
| **5** | `sudo chmod 750 /opt/quickbite/dev/user-service` | Áp dụng chính sách phân quyền bát phân `750` (`drwxr-x---`). |
| **6** | `id user-svc` | Kiểm tra định danh UID, GID và các nhóm phụ thuộc của tài khoản `user-svc`. |
| **7** | `grep user-svc /etc/passwd` | Xác nhận tài khoản đã được thiết lập đúng shell cấm login `/usr/sbin/nologin`. |
| **8** | `ls -ld /opt/quickbite/dev/user-service` | Kiểm tra thuộc tính phân quyền, chủ sở hữu và nhóm của thư mục sau cấu hình. |

---

## II. PHÂN TÍCH BẢO MẬT VÀ NGUYÊN TẮC LEAST PRIVILEGE

### 1. Ý nghĩa của cờ khi tạo System User (`useradd`)
- `-r` (`--system`): Khởi tạo tài khoản hệ thống (system account). Các tài khoản này không bị tính là người dùng thực tế, không có thời hạn hết hạn mật khẩu và không hiển thị trên giao diện đăng nhập desktop.
- `-M` (`--no-create-home`): Tránh tạo thư mục `/home/user-svc`, giảm thiểu rác tài nguyên lưu trữ và bề mặt tấn công.
- `-g quickbite-apps`: Chỉ định nhóm chính (Primary Group) ngay khi khởi tạo.
- `-s /usr/sbin/nologin` (hoặc `/bin/false`): Vô hiệu hóa hoàn toàn khả năng mở interactive shell hoặc SSH vào máy chủ. Kể cả khi tài khoản bị lộ mật khẩu, kẻ tấn công cũng không thể mở phiên làm việc trên server.

### 2. Giải mã ma trận phân quyền Octal `750` (`drwxr-x---`)

$$\mathbf{750} = \underbrace{\mathbf{7}}_{\text{Owner (user-svc)}} \quad \underbrace{\mathbf{5}}_{\text{Group (quickbite-apps)}} \quad \underbrace{\mathbf{0}}_{\text{Others}}$$

```text
    d   r w x   r - x   - - -
    │   └──┬──┘ └──┬──┘ └──┬──┘
    │      │       │       └── Others: 0 (0+0+0) -> Hoàn toàn không có quyền (No access)
    │      │       └────────── Group : 5 (4+0+1) -> Đọc và duyệt thư mục (Read & Execute)
    │      └────────────────── Owner : 7 (4+2+1) -> Toàn quyền (Read, Write & Execute)
    └───────────────────────── Kiểu: d (Directory)
```

- **Owner (`user-svc` - 7):** Có toàn quyền tạo file log, đọc file `.jar`, ghi file tạm và chạy ứng dụng.
- **Group (`quickbite-apps` - 5):** Cho phép các thành viên trong nhóm ứng dụng QuickBite có thể đọc dữ liệu hoặc thực thi giám sát mà không được quyền sửa đổi, phá hoại file thực thi.
- **Others (0):** Hoàn toàn bị cách ly. Bất kỳ tài khoản nào khác trên hệ điều hành cố gắng truy cập thư mục đều nhận thông báo `Permission denied`.

---

## III. KẾT QUẢ XÁC MINH TRÊN TERMINAL

### 1. Xác thực tài khoản và nhóm:
```bash
$ id user-svc
uid=998(user-svc) gid=997(quickbite-apps) groups=997(quickbite-apps)

$ grep user-svc /etc/passwd
user-svc:x:998:997:QuickBite User Service Runner::/usr/sbin/nologin
```

### 2. Xác thực thuộc tính thư mục bảo mật:
```bash
$ ls -ld /opt/quickbite/dev/user-service
drwxr-x--- 2 user-svc quickbite-apps 4096 Nov 30 10:55 /opt/quickbite/dev/user-service
```

---

## IV. KẾT LUẬN
Toàn bộ hạ tầng thư mục và phân quyền hệ thống cho User Service đã được cấu hình chuẩn xác, đáp ứng nghiêm ngặt các tiêu chuẩn an ninh hệ điều hành Linux và sẵn sàng cho kịch bản triển khai tự động hóa `deploy-dev.sh`.
