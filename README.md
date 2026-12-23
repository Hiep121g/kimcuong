# Kim Cương Đấu AI

Game match-3 đấu 1v1 với AI trên bàn kim cương 8×8 chung, làm bằng **Godot 4.7** (GDScript).
Màn hình dọc 9:16, độ phân giải tham chiếu 1080×1920.

<img src="docs/select.png" width="300"> <img src="docs/battle.png" width="300">

## Chạy

Mở thư mục này bằng Godot 4.7 và bấm Play (F5). Cửa sổ desktop hiện ở 540×960; trên điện thoại game tự co theo màn hình.

Game mở vào màn **Đấu tự do**: chọn nhân vật của bạn, đối thủ AI và độ khó, rồi bấm Bắt đầu.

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
- Chống kéo dài: từ lượt 31, hồi HP và khiên giảm 10% mỗi 10 lượt (tối thiểu 20%). Chỉnh trong `game_config.gd`.
- Kỹ năng thường (Mana + cooldown) và Ultimate (100% Nộ).
- Hết nước đi thì xáo bàn, giữ nguyên 64 viên.
- AI chấm điểm heuristic theo tình trạng, chỉ mô phỏng đợt ăn đầu (không biết viên sắp rơi).

## Nhân vật và skill

Mỗi nhân vật có một **màu chủ** (+20% hiệu quả màu đó) và 4 ô skill: nội tại, 2 kỹ năng chủ động (Mana + cooldown), Ultimate (100% Nộ).

| Nhân vật | Màu chủ | Nội tại | Kỹ năng 1 | Kỹ năng 2 | Ultimate |
| --- | --- | --- | --- | --- | --- |
| Lăng Phong (Kiếm Sĩ) | Đỏ | Hút Huyết: hồi 15% sát thương viên đỏ | Trảm Phong: ATK×3 | Phá Giáp: ATK×2,2 bỏ qua khiên, đốt 20% Nộ | Thiên Kiếm: ATK×6 |
| Kim Thạch (Thủ Vệ) | Vàng | Hấp Thụ: 30% khiên dư thành Mana | Thánh Thuẫn: khiên DEF×2,5, giữ qua lượt kế | Sinh Lực Đá: hồi 10% HP + ATK×1,8 | Thành Trì: ATK×4 + khiên DEF×4 |
| Thủy Nguyệt (Pháp Sư) | Xanh dương | Tĩnh Tâm: +8 Mana đầu lượt | Lôi Ấn: đổi 6 viên thành đỏ | Phong Ấn: khóa màu chủ đối thủ 1 lượt, đốt 20% Nộ | Nguyệt Thực: ATK×4 + tạo 1 viên cầu vồng |

Skill và nhân vật là dữ liệu (`data/skills/*.tres`, `data/characters/*.tres`), sửa được trong Inspector của Godot.
Thêm skill mới: tạo `SkillData`, thêm các `SkillEffect` (sát thương, hồi, khiên, đổi màu viên, tạo viên đặc biệt, phong ấn, đốt Nộ...), rồi gán vào nhân vật.
`tools/build_characters.gd` sinh lại toàn bộ dữ liệu mặc định.

Độ khó: Dễ (AI chọn nước kém chính xác, chỉ số ×0,9), Thường, Khó (chỉ số AI ×1,15).

Các thông số cân bằng nằm trong `scripts/game_config.gd` và `scripts/fighter.gd`.

## Cấu trúc

| Tệp | Vai trò |
| --- | --- |
| `scripts/board_logic.gd` | Logic bàn thuần: tạo bàn, nhận diện tổ hợp, đặc biệt, dây chuyền, rơi, cascade, xáo |
| `scripts/board_view.gd` | Hiển thị bàn, thao tác chạm/kéo, diễn hoạt |
| `scripts/main.gd` | Vòng lượt, hiệu quả màu, kỹ năng, giao diện, thắng/thua |
| `scripts/fighter.gd` | Trạng thái một bên trong trận: HP, khiên, Mana, Nộ, cooldown, phong ấn |
| `scripts/data/` | `CharacterData`, `SkillData`, `SkillEffect` (Resource) |
| `scripts/select.gd` | Màn Đấu tự do: chọn nhân vật, đối thủ, độ khó |
| `scripts/game_state.gd` | Autoload lưu lựa chọn giữa các màn |
| `scripts/enemy_ai.gd` | AI đối thủ |
| `assets/gems/` | 21 sprite kim cương cắt từ `assets/source/gem_sheet.png` |
| `tools/cut_sprites.py` | Script cắt sprite sheet (tách nền, giữ quầng sáng) |

## Kiểm thử

```
godot --headless --path . -s tests/run_tests.gd      # kiểm thử logic bàn
KC_AUTOPLAY=1 KC_P=0 KC_E=2 godot --headless --path .   # hai AI tự đấu hết trận (KC_P/KC_E = nhân vật 0..2)
```
