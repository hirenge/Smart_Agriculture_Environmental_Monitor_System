# RUN DEMO SAEMS trên Windows: Device → Server → App

Bản Windows (PowerShell) của [`scripts/linux/RUN-DEMO.md`](../linux/RUN-DEMO.md). Mọi lệnh
chạy bằng **PowerShell** từ **thư mục gốc repo**:

```powershell
Set-Location 'D:\Workspace\10_Projects\HCMUT\HK261\Embedded_System\Assignment\Smart_Agriculture_Environmental_Monitor_System'
```

> [!NOTE]
> Không chạy trực tiếp `.ps1` trong Command Prompt (`cmd.exe`). Riêng thiết bị có wrapper `.cmd`:
> `scripts\windows\run_device.cmd -Action Flash -PowerProfile Direct`

| Script | Việc |
|---|---|
| `scripts\windows\run_device.ps1` | Build/flash firmware, đọc log ESP32 (`Build`, `Flash`, `Read`, `Monitor`) |
| `scripts\windows\run_server.ps1` | Kiểm tra server, xem dữ liệu, tắt/bật broker giả lập mất server (`Check`, `Watch`, `Logs`, `Db`, `Services`, `Gaps`, `Power`, `BrokerStop`, `BrokerStart`) |
| `scripts\windows\run_app.ps1` | Build/cài/chạy app Flutter (`Build`, `Install`, `Run`) |
| `scripts\windows\phone_ap_test.ps1` | Đổi mạng điện thoại cho demo Wi-Fi AP và khôi phục (`Connect`, `Restore`) |
| `scripts\windows\phone_ble_test.ps1` | Cô lập mạng điện thoại cho demo BLE và khôi phục (`Isolate`, `Restore`) |
| `scripts\windows\power_mode.ps1` | Đổi power mode qua Wi-Fi AP khi không có server |
| `scripts\windows\soil_calibration.ps1` | Đọc và hiệu chuẩn cảm biến đất LM393 qua Wi-Fi AP |

## 0. Trước khi demo

1. Kiểm tra Pi và server:
   ```powershell
   .\scripts\windows\run_server.ps1 -Action Services   # 5 service phải "active" (cần Tailscale + SSH)
   .\scripts\windows\run_server.ps1 -Action Check      # server ok + bản ghi mới nhất (cần .local\device-access.json)
   ```
2. Kiểm tra phần cứng & kết nối:
   - ESP32-S3 cắm cáp USB dữ liệu (mặc định `COM16`; nếu cổng khác, thêm `-Port COMx`).
   - Ngắt tải máy bơm khỏi relay khi chưa nghiệm thu công suất.
   - Đảm bảo `.local\device-access.json`, `.local\firmware-ap-access.json` và cấu hình Wi-Fi đã sẵn sàng trước khi `Flash`.
   - Nếu dùng SSH tới Pi (`100.104.200.110`), đăng nhập Tailscale trên Windows (`tailscale up` hoặc qua icon Tailscale ở khay hệ thống).
3. Nếu cần build & flash lại firmware:
   ```powershell
   .\scripts\windows\run_device.ps1 -Action Build -PowerProfile Direct
   .\scripts\windows\run_device.ps1 -Action Flash -PowerProfile Direct
   ```
   *(Một firmware chứa đủ `direct`, `light`, `battery`; đổi mode lúc chạy không cần flash lại.)*

Mở **2 cửa sổ PowerShell** tại thư mục gốc repo và để chạy suốt buổi demo:

```powershell
# Terminal 1 — log ESP32 (thoát: Ctrl+])
.\scripts\windows\run_device.ps1 -Action Monitor

# Terminal 2 — mỗi bản ghi mới về server một dòng (thoát: Ctrl+C)
.\scripts\windows\run_server.ps1 -Action Watch
```

Chứng minh có server thật (mở thêm khi cần):
  Sau khi SSH vào Pi (ssh admin@100.104.200.110), bạn chạy một trong các lệnh sau để xem tên model đầy đủ của Raspberry Pi:

  1. Xem trực tiếp tên model đầy đủ (chuẩn nhất):
    tr -d '\0' < /proc/device-tree/model; echo
  (Ví dụ sẽ in ra dạng Raspberry Pi 4 Model B Rev 1.5.)
  2. Hoặc xem kèm mã phần cứng & revision:
    grep -E "Model|Revision|Hardware" /proc/cpuinfo

  3. Nếu muốn xem thêm dung lượng RAM, kiến trúc CPU và hệ điều hành:
    free -h && uname -m && grep PRETTY_NAME /etc/os-release

```powershell
# Terminal 3 — log broker, ingestor, API trên Pi (journalctl)
.\scripts\windows\run_server.ps1 -Action Logs

# Terminal 4 — 5 dòng SQLite mới nhất trên Pi, received_at do Pi ghi
.\scripts\windows\run_server.ps1 -Action Db
```

- Dashboard web của server: <https://admin.tailb1f0ba.ts.net/> (đăng nhập user `admin`). Mở được từ máy bất kỳ có Internet, kể cả điện thoại chỉ dùng 4G.
- Tài liệu API (OpenAPI/Swagger, cũng cần đăng nhập): <https://admin.tailb1f0ba.ts.net/docs#/>.

Cùng một `seq` phải xuất hiện lần lượt ở T1 → T3 → T4 → app/dashboard.

## 1. Online: ESP32 → MQTT TLS → Pi → HTTPS → App

1. Mở app trên điện thoại/emulator (hoặc chạy `.\scripts\windows\run_app.ps1 -Action Run -Target Pixel6`).
2. Đăng nhập user `admin` (mật khẩu đã cấu hình trên Pi).
3. **Settings** → chọn nguồn **Server** (`https://admin.tailb1f0ba.ts.net`, `farm-01`).
4. Dashboard hiện nhiệt độ, độ ẩm, ánh sáng; `data_mode = real`.

Đạt khi số trên app khớp dòng mới nhất ở T2, `seq` ở T1 và T2 tăng đều, LED ESP32 **xanh lá**.

## 2. Wi-Fi AP trực tiếp (không cần server)

```powershell
.\scripts\windows\phone_ap_test.ps1 -Action Connect   # tắt mobile data, nối điện thoại vào SAEMS-farm-01
```

Trên app: **Kết nối trực tiếp → Dùng Wi-Fi trực tiếp**, nhập mã thiết bị (= mật khẩu AP trong `.local\firmware-ap-access.json`), quay lại Dashboard làm mới, rồi **Đọc cấu hình thiết bị**.
Đạt khi app đọc được telemetry/cấu hình từ `http://192.168.4.1` lúc mobile data tắt; LED **xanh dương**. Không gửi lệnh bật relay.

Khôi phục mạng điện thoại:

```powershell
.\scripts\windows\phone_ap_test.ps1 -Action Restore
```

## 3. BLE trực tiếp

Bật Bluetooth trên điện thoại, sau đó chạy:

```powershell
.\scripts\windows\phone_ble_test.ps1 -Action Isolate   # tắt Wi-Fi + mobile data; giữ Bluetooth bật
```

Trên app: **Kết nối trực tiếp → Quét ESP32 → SAEMS-farm-01**. Android hỏi passkey 6 số: số này in trong log T1 (tìm `passkey`). Đạt khi Dashboard có telemetry lúc Wi-Fi và mobile data đều tắt.

Khôi phục mạng điện thoại:

```powershell
.\scripts\windows\phone_ble_test.ps1 -Action Restore
```

## 4. Bài test Giai đoạn 4 của PRD: mất server → offline → gửi bù

```powershell
.\scripts\windows\run_server.ps1 -Action BrokerStop   # giả lập server sập; hỏi mật khẩu sudo của admin trên Pi
```

1. T1: ESP32 vẫn lấy mẫu, `pending` tăng; LED **vàng nhấp nháy**. T2 báo không có bản ghi mới.
2. Trong lúc server tắt, điện thoại xem dữ liệu trực tiếp qua Wi-Fi AP hoặc BLE (mục 2 hoặc 3).
3. Sau 2–3 chu kỳ:
   ```powershell
   .\scripts\windows\run_server.ps1 -Action BrokerStart
   ```
4. T1: MQTT nối lại, `SYNC_MANAGER: Sync ... pending=` giảm về 0; LED **tím** rồi **xanh lá**.
5. Kiểm tra không mất bản ghi (cột `missing` phải là 0):
   ```powershell
   .\scripts\windows\run_server.ps1 -Action Gaps
   ```

Bản có báo cáo tự động (ĐẠT/KHÔNG ĐẠT, ghi Markdown):

```powershell
.\services\mini-server\.venv\Scripts\python.exe .\scripts\acceptance\stage4_resilience.py --ssh admin@100.104.200.110 --offline-minutes 3
```

## 5. Cảnh báo Telegram

Trên app: **Thiết bị → Ngưỡng & chu kỳ**, đặt `temp_max` thấp hơn nhiệt độ phòng → Telegram báo, Dashboard có chip cảnh báo, T2 cột `alarm` khác 0. Trả ngưỡng về cũ → tin "đã trở lại bình thường".

## 6. Đổi chế độ năng lượng (không flash lại)

Nên đổi **qua server**: lệnh được lưu trên server (MQTT retained), ESP32 nhận ngay lần nối MQTT kế tiếp, kể cả khi đang Deep Sleep. Không cần nối Wi-Fi AP, laptop vẫn ở Wi-Fi thường.

```powershell
.\scripts\windows\run_server.ps1 -Action Power                                          # đọc mode/chu kỳ server đang quản lý
.\scripts\windows\run_server.ps1 -Action Power -PowerMode light                         # Light Sleep, giữ chu kỳ cũ
.\scripts\windows\run_server.ps1 -Action Power -PowerMode battery -TelemetryIntervalSeconds 60   # Deep Sleep, chu kỳ 60 s
.\scripts\windows\run_server.ps1 -Action Power -PowerMode direct -TelemetryIntervalSeconds 10    # trở lại Direct, chu kỳ 10 s
```

Lệnh chờ tới khi `sync_state = applied` (ở Battery có thể mất tới một chu kỳ ngủ) và giữ nguyên ngưỡng đã lưu. Trên app: nguồn **Server → Thiết bị → Ngưỡng & chu kỳ → Chế độ năng lượng → Lưu**. T1 in dòng `Power profile` ở chu kỳ lấy mẫu kế tiếp.

Đổi trực tiếp qua Wi-Fi AP (`.\scripts\windows\power_mode.ps1 -Action Set -Mode ...`) chỉ dùng khi không có server (laptop phải nối Wi-Fi `SAEMS-farm-01`).

## 7. Hiệu chuẩn cảm biến đất LM393 (khi có que đo hoạt động)

Laptop phải kết nối Wi-Fi `SAEMS-farm-01`:

```powershell
.\scripts\windows\soil_calibration.ps1 -Action Read
.\scripts\windows\soil_calibration.ps1 -Action Calibrate -DryRaw 4095 -WetRaw 2080
```

Nhấn EN/reset ESP32 sau khi lưu. Không cần flash lại.

## 8. Lỗi thường gặp

| Hiện tượng | Cách xử lý |
|---|---|
| `SyntaxError: Unexpected token '<'` khi chạy `.ps1` | Đang chạy trong CMD; chuyển sang PowerShell (`powershell`) hoặc dùng `run_device.cmd` |
| `COM16 is listed but cannot be opened` | Đóng Serial Monitor/terminal khác đang giữ `COM16`, rút/cắm lại cáp USB |
| `API watch failed` | Server đang tắt (đúng lúc test mục 4) hoặc thiếu/sai token trong `.local\device-access.json` |
| `SSH ... failed` | Kiểm tra Tailscale đã đăng nhập trên Windows (`tailscale status`) và đúng `-PiHost 100.104.200.110` |
| `Laptop is not connected to the ESP32 AP` | Nối laptop vào Wi-Fi `SAEMS-farm-01` trước khi chạy `soil_calibration.ps1` / `power_mode.ps1` |
| Độ ẩm đất luôn 0 %, `soil_raw=4095` | Module/dây LM393 hỏng hoặc chân AO chưa vào GPIO4 |

## 9. Tiêu chí kết luận

- Online: ESP32 thật → MQTT TLS → Pi/SQLite → HTTPS → app/dashboard.
- Wi-Fi AP và BLE: app đọc telemetry/cấu hình khi không có Internet.
- Offline: ESP32 không treo, `pending` tăng khi mất server, về 0 sau khi nối lại, `Gaps` báo `missing = 0`.
- Cảnh báo: Telegram khi vượt ngưỡng và khi trở lại bình thường.
- Runtime: đổi `direct ↔ light ↔ battery` qua server/app mà không flash lại.
