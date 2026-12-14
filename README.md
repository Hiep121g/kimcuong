# Kim Cương Đấu AI

Game match-3 đấu 1v1 với AI trên bàn kim cương 8×8 chung, làm bằng **Godot 4.7** (GDScript).
Màn hình dọc 9:16, độ phân giải tham chiếu 1080×1920.

![Ảnh chụp](docs/screenshot.png)

## Chạy

Mở thư mục này bằng Godot 4.7 và bấm Play (F5). Cửa sổ desktop hiện ở 540×960; trên điện thoại game tự co theo màn hình.

Thao tác: chạm một viên (hiện 4 góc sáng) rồi chạm viên kề bên, hoặc kéo viên sang ô kề bên.

## Luật đã làm (bản prototype)

- Bàn 8×8 dùng chung, 5 màu sinh đều 20%. Bàn đầu không tự ăn và luôn có nước đi.
- Đổi viên kề ngang/dọc. Không tạo tổ hợp thì hai viên quay lại, không mất lượt.
- Tổ hợp: 3 thẳng; 4 thẳng → viên sọc (ngang tạo sọc dọc, dọc tạo sọc ngang); 5 thẳng (kể cả kèm nhánh) → viên cầu vồng (đổi với viên bên cạnh là xóa hết màu đó);
  L/T → nổ 3×3. Vuông 2×2 không tính.
- Viên đặc biệt kích hoạt khi nằm trong tổ hợp, nổ dây chuyền khi bị trúng. Hai viên đặc biệt cạnh nhau đổi trực tiếp để kết hợp (đủ bảng mục 8).
- Hiệu quả màu: đỏ sát thương (ATK × 0.4 mỗi viên), xanh dương +5 Mana, vàng khiên (DEF × 20%), xanh lá +2% Max HP, tím +2% Nộ.
- Cascade tính 100%. Combo 6 thưởng 1 lần di chuyển, tối đa 1 lần mỗi lượt gốc.
- Khiên hấp thụ trước HP, bị xóa khi lượt quay về chủ sở hữu.
- Bên ATK cao đi trước (hòa thì người chơi). Một lượt = người + máy. Mỗi 10 lượt +10% sát thương.
- Kỹ năng thường (Mana + cooldown) và Ultimate (100% Nộ).
- Hết nước đi thì xáo bàn, giữ nguyên 64 viên.
- AI chấm điểm heuristic theo tình trạng, chỉ mô phỏng đợt ăn đầu (không biết viên sắp rơi).

Các thông số cân bằng nằm trong `scripts/game_config.gd` và `scripts/fighter.gd`.

## Cấu trúc

| Tệp | Vai trò |
| --- | --- |
| `scripts/board_logic.gd` | Logic bàn thuần: tạo bàn, nhận diện tổ hợp, đặc biệt, dây chuyền, rơi, cascade, xáo |
| `scripts/board_view.gd` | Hiển thị bàn, thao tác chạm/kéo, diễn hoạt |
| `scripts/main.gd` | Vòng lượt, hiệu quả màu, kỹ năng, giao diện, thắng/thua |
| `scripts/fighter.gd` | Chỉ số nhân vật: HP, khiên, Mana, Nộ, kỹ năng |
| `scripts/enemy_ai.gd` | AI đối thủ |
| `assets/gems/` | 21 sprite kim cương cắt từ `assets/source/gem_sheet.png` |
| `tools/cut_sprites.py` | Script cắt sprite sheet (tách nền, giữ quầng sáng) |

## Kiểm thử

```
godot --headless --path . -s tests/run_tests.gd      # kiểm thử logic bàn
KC_AUTOPLAY=1 godot --headless --path .              # hai AI tự đấu hết trận
```
