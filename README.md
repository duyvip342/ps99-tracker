# PS99 Tracker

Script chỉ đọc kho PS99 chính/event qua Library.Client.Save.Get và Library.Items.From. Không quét Dex/Workspace, không mua/bán/xóa/equip/sử dụng vật phẩm. Không dùng kho PSX.

## Sử dụng

Copy `settings.example.lua`, điền **writeToken của bản hosting** vào setting riêng trong executor rồi chạy:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/duyvip342/ps99-tracker/main/loader.lua?t="..os.time()))()
```

`tracker-example.lua` là bản gộp setting mẫu + script để copy một lần. Không commit setting thật hoặc token. HTTP dùng `request`, `http_request`, `syn.request` hoặc `http.request`, tương tự Camp. Executor phải đọc được các module client PS99. Không cần mật khẩu/cookie Roblox. Mật khẩu admin web khác writeToken gửi dữ liệu.

## Chọn đúng dữ liệu

- `intervalSeconds=60/120/180`: mỗi chu kỳ gửi đúng một POST, không retry dồn khi mạng lỗi. Phần đọc metadata được rải từ 10% tới 95% chu kỳ, mỗi vật phẩm nhường một lượt scheduler. Sai dữ liệu/không kịp quét thì giữ dữ liệu cũ trên web, không gửi bản thiếu. Thời điểm mạng/server nhận có thể lệch do độ trễ; đây không phải snapshot kho nguyên tử tại một thời điểm.
- `send.Pet.enabled=true` cần ít nhất một rule đủ `class`, `name`, `rarities`. `{class="Exclusive",name="Huge",rarities="all"}` lấy toàn bộ Huge; Titanic/Gargantuan tương tự. `name` cũng nhận `titan`/`gag` cho hai nhóm đó. Muốn pet cụ thể thì ghi ID/tên chuẩn đầy đủ, ví dụ Huge Cat. Không tìm theo chuỗi con tùy ý.
- `class="Pet"` nhận mọi loại pet, `Exclusive` nhận pet thuộc Exclusive hoặc Huge/Titanic/Gargantuan. `name="all"` không giới hạn tên trong class đó.
- `rarities="all"` lấy cả 6 biến thể: Normal, Golden, Rainbow, Shiny, Shiny Golden, Shiny Rainbow. Có thể chọn một biến thể hoặc danh sách. Độ hiếm gốc từ definition được gửi riêng tại `rarity`; biến thể tại `variant`. Không gộp lẫn các biến thể.
- Potion, Enchant và Item cần `class`, `name`, `level`. Cấp là số, I/II/III hoặc danh sách; `level="all"` nhận mọi cấp, kể cả đồ không phân cấp. Không được bỏ trống khi bật. Khi tắt nhóm, được để `rules={}` hoặc bỏ rules.
- Item `class` là class thực trong Save.Inventory, ví dụ Misc, Lootbox hoặc Currency. `class="all",name="all",level="all"` lấy các class còn lại ngoài Pet/Potion/Enchant. Chỉ dùng khi thật sự muốn gửi tất cả; có thể vượt giới hạn web.
- Số lượng lấy từ item:GetAmount, gộp theo class + ID + tier + biến thể + rarity. Một vật phẩm khớp nhiều rule vẫn chỉ tính một lần. Không coi UID instance là ID ảnh; packet có itemId/sourceClass riêng, id chỉ là ảnh Roblox nếu hợp lệ.

## Web và trạng thái

Mỗi report gồm groups, timestamp và tracking settings không chứa token. Nhóm được gửi thay nguyên nhóm đã chọn, nên món ngoài rule không xuất hiện trong snapshot nhóm đó. Nhóm tắt không ghi đè nhóm cũ trên web; chi tiết Account hiển thị nhóm đang tắt để phân biệt dữ liệu cũ. Bộ lọc Setting của web vẫn độc lập và không điều khiển script.

Web dùng khoảng cách giữa **hai lần nhận thành công gần nhất** để đo nhịp gửi, không tin thời gian máy để xác định online. Quá hai nhịp không có report sẽ Offline. Lần đầu chưa đo được thì dùng interval khai báo làm mốc tạm và hiển thị đang đo. Một acc có nhiều script cùng gửi sẽ làm sai nhịp: chỉ chạy một reporter/acc. Không suy Huge/h từ việc pet bị trade hoặc đổi số lượng.

Giới hạn backend: 5.000 dòng gộp/acc, 2 MiB/report. Script chỉ giữ tối đa 100.000 key trong một lượt quét; kho lớn cần chọn hẹp hơn hoặc tăng chu kỳ. Đổi setting thì chạy lại; bản trước tự Stop, không tạo hai vòng gửi. Dừng thủ công:

```lua
getgenv().DuyDuyTracker.Stop()
```

Xem trạng thái tại `getgenv().DuyDuyTracker`: status, sent, cycles, progress, lastSentAt, lastError. Không in token/request headers vào console. Qua server khác cần executor tự chạy lại loader; reporter không tự teleport/hop hoặc chèn script sau teleport.

## Build và kiểm tra

`python build.py` tạo tracker.lua và tracker-example.lua từ src. `python test.py` dùng Luau CLI (đặt LUAU_BIN hoặc .tools/luau.exe). Compile bản production mà không chạy nó trên máy; test riêng mô phỏng Save/Items/request kiểm tra lọc, số lượng, rarities, cadence và cleanup. Không đánh đồng test mô phỏng với kiểm tra kho thật trong Roblox.
