# SỔ TAY QUY TRÌNH KỸ THUẬT DR7-STUDIO (`pipelines.md`)

Tài liệu quy trình tác nghiệp chính thức ở root `DR7-Studio`, tách khỏi Hiến pháp [AGENTS.md](AGENTS.md) để giữ `AGENTS.md` gọn (`<= 14 KB`) trong khi bảo toàn 100% thông số kỹ thuật bắt buộc.
Khi Owner giao bất kỳ tác vụ nào thuộc các mục dưới đây, agent **BẮT BUỘC mở đọc đúng mục tương ứng trong `pipelines.md` trước khi thực hiện**.

---

## `[PIPE-ASSET]` Quy Trình Phân Loại Đầu Vào, Bóc Tách, Tách Nền & Đóng Gói Nhân Vật

### 1. Phân loại đầu vào bắt buộc (Chốt D7)
- **1a. Nhân vật mới từ ý tưởng (`imagegen` từ 0 via Codex CLI)**:
  1. Luôn hỏi **kích thước** + **phân loại** (`tướng chính` dùng nút skill hay `quái/boss` dùng AI) trước khi dựng.
  2. Ra bản **demo trước** → Owner chốt demo → dựng đủ bộ hoạt ảnh atlas (hỏi thêm **tốc độ**, **độ cao bay** nếu là quái bay) và đóng gói bundle Godot ra Web/APK/iOS.
  3. Sau khi Owner Human Test duyệt chốt → chuyển sang `assets/<id>/` và **xóa toàn bộ file demo trung gian `/work`, `review/` & script vá tạm (D6 / Điều 5)**.
- **1b. Nhân vật có sẵn Sprite Sheet (`Exact Sheet Fidelity`)**:
  1. Giữ nguyên **100% cấu trúc và màu sắc bản gốc (`Zero AI Redraw`)**.
  2. Nếu chưa đạt độ nét pixel chuẩn (Mục `[PIPE-ASSET]` mục 4), nâng độ nét lên bằng chuẩn mà **không phá vỡ cấu trúc**; hỏi **kích thước**, **tốc độ**, **phân loại** nếu thiếu.
  3. Nếu sheet thiếu hoạt ảnh theo bộ chuẩn phải **hỏi lại Owner có cần thêm cho đủ không**; mọi hoạt ảnh xuất ra phải đồng bộ 100% nhân vật gốc, không sai lệch giữa các clip.
- **1c. Ảnh thường (không phải pixel — áp dụng cả nhân vật lẫn item)**:
  - Bắt buộc **convert về đúng pixel chuẩn Hiến pháp trước**, sau đó hỏi kích thước nếu thiếu.

### 2. Kiến trúc `Combined 1-Layer` & Thông số kỹ thuật bóc tách (Chuẩn `trunks_rage`)
- **Lớp thân duy nhất**: `1 Quad / 1 Draw Call` cho phần thân khi tắt FX; **cấm vĩnh viễn `layered_3d_depth` / `Hướng 2`**.
- **Ki / Aura độc lập**: Với nhân vật có Ki, xuất và điều khiển độc lập dùng chung nhiều hoạt ảnh thân (mặc định, không hỏi lại); thân không tách chi/cánh theo chiều sâu. Sheet đã gộp không tách an toàn thì báo giới hạn, không AI redraw để nhận bảo toàn pixel.
- **Phân tách cụm 2D (`2D Component Ownership Masking`)**: Nhãn liên thông 2D `3×3`/`5×5`, loại header/footer/chữ thừa/vạch chia `1px`, ghép liền chiêu chia khúc vào đúng tọa độ tay.
- **Tách nền 2 giai đoạn**:
  1. Đục thủng 100% hốc nền kín (`enclosed_key_pockets == 0`, `opaque_key_px == 0`) trước khi khử viền.
  2. Khử pha viền `1px` (`outer_ring_spill_fraction <= 0.005`), giữ `alpha_hardness_pct >= 95%` (với pixel art).
- **Tâm gốc chống trượt chân & Cấm rung khung hình (Bắt buộc)**:
  - `X` trên mọi clip đứng đất/vận công/phóng chiêu (`idle*`, `power_up`, `energy_recover`, `barrier_cast`, `kame_*`, `atomic_*`...) bắt buộc khóa theo **trung điểm 2 bàn chân (`stance_mid = 0.5*(L_foot + R_foot)`)** về đúng `anchor_x` (`±1.0 px`) và `boot_y = anchor_y - 1` (`row_ground_y`).
  - **Cấm** căn theo `median` pixel toàn thân hoặc bbox bị kéo lệch bởi tay vươn/FX gây giật ngang khi phát hoặc lật ngang. Bắt buộc đo tự động `stance_mid` từng frame trước khi repack/Human Test.
  - Khung `[W, H]` bội số của `16`; `centered = false`, `offset = Vector2(-anchor_x, -anchor_y)`.
- **Texture Atlas Engine**: **1 trang PNG duy nhất (`pages == 1`, `<= 4096 × 4096 px`)**, lọc **`Nearest` (`texture_filter = 1`)**, tốc độ **`60Hz` ticks** trên `.tres` + `engine-export.json`, đặt `.gdignore` trong `source/` & `clips/`. **Không giữ `godot-sprite3d/` hoặc `aseprite/`** trong bundle phát hành.

### 3. Bộ clip chuẩn, hướng nhìn, Walk/Run & Loại bỏ bắt buộc `turn` (Chốt 5A)
- **Bộ clip tham chiếu**: `idle`, `walk`, `run`, `jump`, `attack_light`, `attack_heavy`, `power_up`, `aura_loop`, `hit`, `ko` (+ kỹ năng đặc trưng).
- **Không tạo `lose`, `guard`, `win`** (Owner chốt phạm vi chung — giữ WARN tham chiếu, không tạo clip giả).
- **Loại bỏ bắt buộc `turn` cho nhân vật mới (Chốt Owner 2026-11-14 / 2026-11-19 / 2026-12-01 — 5A)**: Không cần tạo clip `turn` mới; mặc định dùng lật ngang nhanh (`instant_flip`). Các clip `turn` đã nghiệm thu trên 6 quái cũ (`t_rex`, `bat_chiroptera`, `spinosaurus`, `chilopoda`, `dilophosaurus`, `sarcosuchus`) giữ nguyên đóng băng để bảo toàn SHA-256 & contract test.
- **Hiệu ứng va chạm mặc định**: Vụ nổ va chạm dùng `assets/fx/powerup_explosion/` (`scale 0.68`); đòn đánh thường (`melee`, `144px`) & đánh nặng (`heavy`, `216px`) dùng `assets/fx/hit_impact/` (`hit_impact.tres`, 7 frame 60Hz Nearest) trừ khi nhân vật có yêu cầu riêng.
- **Chu kỳ `walk` / `run`**: `walk` tiến pha liên tục `0→N-1→0`, đủ 2 nhịp chân đối, cấm ping-pong hay trùng pose đóng vòng (nhân vật đứng 2 chân góc 3/4 áp dụng `.agents/skills/create_atlas/references/bipedal-walk-synthesis.md`). `run` phải có dáng chạy riêng, không tăng tốc `walk`.
- **Quái bay**: Xác nhận hướng nòng súng/đầu trên pose nguồn bằng tọa độ pixel cụ thể; chiều chuyển động, hướng nhìn, điểm phát skill và lật ngang đồng bộ 100% theo hướng đó ở Human Test, Godot Web và APK.

### 4. Mốc độ nét chuẩn — T-rex (`2026-11-12`) & Thẩm mỹ mặc định
- Đối chiếu [docs/art-standards/t-rex-sharpness-reference.png](docs/art-standards/t-rex-sharpness-reference.png) và [docs/art-standards/character-pixel-sharpness.json](docs/art-standards/character-pixel-sharpness.json): **1px gameplay, Nearest**, alpha thân 100%; VFX được alpha mềm (`idle0` mẫu 384×256, anchor `[176,224]`, Sobel **245.516**). Đo bằng `python3 tools/art/measure_pixel_sharpness.py <frame.png>`, không blur/sharpen/dither ép số.
- Quái thú/sinh vật mặc định phong cách **"Hung tợn"** (nanh nhọn, mắt dữ, vuốt bén, màu đậm) trừ khi Owner chỉ định riêng. Công bố đủ metrics chuẩn trong `assets/roster.json`.
- **Cổng `motion_quality`**: Kiểm thử kỹ thuật `exit 0` không chứng nhận hoạt ảnh tự nhiên. Frame bị xé/hở khớp/mất kết nối/biến dạng/xuyên sai giải phẫu = `FAIL`. Cấm cắt xé ảnh tĩnh thành mảnh xoay/vá; luôn duyệt `filmstrip` trên 3 nền (sáng, tối, ô cờ) ở tốc độ thực trước Human Test.

---

## `[PIPE-ITEM]` Quy Trình Chuẩn Cho Mọi Item Game (`assets/items/`)

1. Convert ảnh về pixel chuẩn trước khi đóng gói `1 PNG atlas, 60Hz Nearest, alpha thân 100% (0/255), .gdignore trong source/ & clips/`.
2. Đạt đủ **4 yếu tố bắt buộc** đồng bộ 1:1 Godot ⇄ Localhost ⇄ Mobile:
   - **Icon Balo (`bag` mode)**: Icon tĩnh nguyên bản, **ẩn 100% hiệu ứng**.
   - **Quét sáng chéo (`diagonal_body_sheen`)**: Nằm gọn trong silhouette item, chỉ bật khi nằm chờ trên map.
   - **Rơi từ quái (`drop_physics`)**: Nhảy lên `10px` → rơi chạm `ground_y` → lăn `10px` rồi mới bật sáng chéo.
   - **Nhặt vào người & Sân Tập (`pickup_physics`)**: Tắt sáng chéo, bay vào thân người nhặt và **thu nhỏ dần** đến khi vào balo; có chế độ test rơi & nhặt trong Godot Sân Tập.

---

## `[PIPE-MAP]` Quy Trình Bản Đồ 2D, Địa Hình Mềm Mại & Cây Tiền Cảnh (`assets/maps/`)

1. **Hậu cảnh trung thực & Phủ kín (`D1 expand`)**:
   - Giữ màu và bố cục ảnh gốc; dùng `cover` đồng hệ số X/Y cho riêng nền, không dải đen.
   - **Cấm ghép rời 2 bên** gây vết cắt/lệch vật lý; mở rộng/nối map bắt buộc tham chiếu điểm cuối đoạn trước để khớp nối liền mạch hình ảnh lẫn vật lý (inpaint trung tâm qua Codex CLI + DP seam khi cần).
   - Mặt đất phủ tới đáy viewport; cấm lật gương hay phá cấu trúc nguồn.
2. **Địa hình tự nhiên mềm mại — Cấm tile khối đất vuông góc kiểu cũ (Chốt Owner 2026-11-30)**:
   - Đối chiếu mẫu chuẩn [docs/art-standards/teinan-slope-terrain-reference.png](docs/art-standards/teinan-slope-terrain-reference.png) (`Sườn núi Teinan`).
   - **Cấm dựng tile khối đất hay vách cắt hộp vuông góc `90°` kiểu platformer cũ**; thiết kế mặt sàn tương tác và bậc địa hình **mềm mại, tự nhiên** (gò đá-cỏ bo mềm, đá tảng phủ cỏ, thảm cỏ/hoa/bụi chảy kín xuống đáy màn hình), vẫn bóc `ground_tileset.png` `32×32` (`scale 2×=64px`, `ppu_reference=64`) và va chạm rắn đồng bộ 1:1 qua `terrain.json` / `arena-stage.json`; chỉ thêm `One-Way Platforms` khi được chỉ định rõ.
   - Ngưỡng nhảy chạm đơn của Hero (`Son Goku`, `Tapion`) là **`100.0 px`** (`vy = -632.4555, g = 2000`) → mọi bậc đi bộ hai chiều không cần bay phải giữ biên độ `<= 92–94 px`.
3. **Kích thước thế giới độc lập màn hình & Camera ngang (Owner 2026-11-17)**:
   - Neo kích thước thế giới và biên gameplay theo góc nhìn K70E chuẩn; không lấy mép viewport làm biên map, va chạm hay giới hạn di chuyển.
   - Màn hẹp hơn cuộn camera theo player giới hạn tại biên map chuẩn; camera dọc trên map cao dùng hàm liên tục $C^0$ + lò xo tới hạn $C^2$ tránh giật khung hình.
4. **Bậc địa hình rắn, tương tác chân–đất, cây tiền cảnh & Shenron (Owner 2026-11-17/18)**:
   - Bậc hạ cấp có mặt ngang đủ rộng; đi xuống mép bậc rơi theo trọng lực ngay frame đầu tiên tâm chân vượt mặt cắt; đi ngược lên bị mặt cắt chặn và chỉ vượt khi nhảy đủ cao. Skill/đạn phải dừng khi chạm mặt cắt/khối đất.
   - Căn chân nhân vật lùi vào mặt sàn đi được trong ảnh (~`23px` màn hình từ chân đến mép trước), đo mặt cắt tại đúng độ cao chân nhân vật; AI dùng cùng cao độ.
   - Thứ tự lớp: `Z_map < Z_cây < Z_nhân_vật`; gốc cây nằm dưới mặt đi trên vách đất như ảnh mẫu.
   - **Tương tác chân–đất**: Dynamic Pixel Contact Shadow bám bề mặt đỡ gần nhất (cấm vẽ elip thô) + Footstep/Landing Dust Pixel FX.
   - **Shenron**: Đặt theo **tâm camera hiện tại** + cao độ sàn tại khu vực người gọi, không quay về tâm map gốc.
   - **Duyệt Demo**: Map mẫu mới phải xuất demo chạy thử trên Godot Web & K70E để Owner nghiệm thu trước khi nhân bản `35 map` (`D10`).
5. **Chuẩn Header Chuyển Map Kính Mờ Nổi Trên Cao, Thuật Toán Hiện Theo Khoảng Cách `<= 20px` & Quy Tắc Tương Tác (Chốt Owner 2026-12-01)**:
   - **Kiểu dáng bắt buộc (`MapPortalController.gd`)**: Dùng **thẻ header bo góc kính mờ xuyên thấu thấy rõ hậu cảnh** (`alpha nền kính ~0.22..0.32`, viền bạc kính mờ, ánh bóng nhẹ cạnh trên, mũi tên vẽ vector sắc nét tránh lỗi thiếu font emoji trên Web/Mobile, chữ trắng có viền tối rõ nét), kích thước lớn dễ bấm trên Mobile & Web (`cổng biên ngang ~248–348 × 86 px`, `cổng nhánh giữa map ~290–372 × 88 px`), đặt **nổi lên cao** (`~315 px` trên mặt sàn với cổng biên ngang và `~435 px` trên mặt sàn dọc đường mòn với cổng nhánh giữa map, luôn kẹp không đè HUD trên).
   - **Bãi bỏ kiểu cũ**: Bỏ hoàn toàn cột kính dọc `26 px` chắn sát mép đất và khung mũi tên vuông đặt dưới mặt đất gây vướng joystick/phím kỹ năng.
   - **Thuật toán hiện theo khoảng cách `<= 20 px` & khóa bấm khi ẩn**:
     - Mặc định **ẩn hoàn toàn** bảng header khi nhân vật đứng xa lối chuyển map (`khoảng cách biên thân nhân vật tới vùng cổng > 20 px`).
     - Chỉ khi nhân vật tiến gần lối chuyển map trong phạm vi **`<= 20 px`** (`PORTAL_PROXIMITY_REVEAL_PX = 20.0`, hỗ trợ tùy biến `reveal_distance_px`) bảng kính mờ của đúng lối đó mới hiện ra.
     - **Chỉ khi bảng đang hiện mới cho phép bấm/chạm vào bảng để chuyển map** (`hit_test_portal_header` bắt buộc kiểm `is_portal_header_visible == true`; bấm vào vị trí bảng khi đang ẩn không có tác dụng).
   - **Quy tắc chuyển map cho 2 loại cổng**:
     1. **Cổng nối phương ngang (`transitions.left` / `transitions.right`)**: Hỗ trợ đồng thời **2 cách** — chạm/bấm trực tiếp vào bảng header kính mờ khi đã hiện (`<= 20 px`) **HOẶC** chạy/bay đuổi tới điểm cuối cùng của map để tự động chuyển map.
     2. **Cổng nhánh giữa map (`transitions.entrances`, ví dụ Ngoại ô → Thành phố Capsule Map 5, Thành phố Capsule → Ngoại ô, Ngoại ô → Đường Vào Núi Map 6)**: Khi nhân vật tiến gần trong vùng `<= 20 px` chỉ hiện bảng kính mờ rồi tự ẩn khi đi xa; **tuyệt đối KHÔNG tự chuyển map bằng di chuyển chạm, chạy ngang, nhảy hay bay chạm (`step_portal_character_touch` bỏ qua toàn bộ `entrance:*`)** — bắt buộc người chơi **chạm cảm ứng trực tiếp (Mobile) hoặc click chuột (PC) vào bảng header khi đang hiện**.
   - **Đăng ký Data-Driven**: Mọi map mới bắt buộc khai báo trong `assets/maps/world_registry.json` (tự đồng bộ Client `ArenaSandbox.gd`, `server/headless_zone_server.gd`, `tools/preview/server.py`) và đồng bộ `WORLD_MAP_REGISTRY` trong `cloudflare/alpha-staging/src/worker.js` (pass `tests/test_worker_do_parity.mjs`).

---

## `[PIPE-TEST]` Quy Trình Human Test, Sân Tập Godot Web Thật & Đối Chiếu K70E

1. **Ba khu vực chức năng tại `localhost:8080` (không chuyển sang URL demo khác khi chọn nhân vật)**:
   - **Tab 1 — Human Test**: Soi từng clip/frame với scrubber, thước X/Y, 3 nền (sáng/tối/ô cờ), `RGBA`, khoanh `Rect` → `[DR7-EDIT-SPEC]`, kiểm định Item Ngọc Rồng, bước `60Hz` Rust WASM. Nhân vật chờ duyệt tách khỏi `assets/roster.json` và ghi rõ `Human Test` (`review/`).
   - **Tab 2 — Sân Tập Godot Web Thật**: Chạy trực tiếp bản export Godot 4.7.2 Web (`build/web/index.html`) kèm chọn profile thiết bị (K70E, 20:9, 720p, FHD 16:9), thông số khung/kích thước sân tập và nút tải APK/IPA. **Không dùng Canvas2D giả lập làm Sân Tập**. Server `./loop.sh serve` tự tải Godot 4.7.2 + Export Templates + xuất `build/web/index.html` nếu thiếu.
   - **Tab 3 — Chỉ Số Nhân Vật**: Menu riêng trên `localhost:8080` (**tuyệt đối không nhúng UI vào màn Godot Web thật để tránh tràn UI**), đồng bộ động 100% nhân vật hiện tại & tương lai từ `assets/roster.json` + `assets/config/character_balance.json`, xuất gói JSON `[DR7-BALANCE-SPEC]` để AI agent cập nhật chuẩn vào codebase.
2. **Vòng lặp kiểm thử (`./loop.sh test`)**:
   - Chạy đủ 5 nhóm: Governance & SHA-256 Parity + Python/E2E + 15 Godot 4.7.2 Headless + 2 OpenGL3 Compatibility Shader (`xvfb-run`) + Rust `cargo test`.
   - Tối đa **5 vòng phân tích → sửa → `./loop.sh test`** cho mỗi lỗi; quá 5 vòng phải dừng báo Owner kèm bằng chứng.
3. **Chuẩn K70E & đồng bộ 4 nền tảng**:
   - Redmi K70E (`2712×1220`) là thiết bị chuẩn. Mỗi lần chốt version phải đồng bộ 1:1 `Localhost Godot Web ⇄ Android APK ⇄ iOS IPA unsigned ⇄ Windows setup.exe` từ cùng nguồn asset/map/camera/tick `60Hz` + xác minh SHA-256 & đẩy tự động lên Cloudflare Staging (`ci.yml` / `./loop.sh deploy-staging`).

---

## `[PIPE-CLEANUP]` Quy Trình Dọn Dẹp Di Sản Sau Nghiệm Thu & Cổng Kiểm Tra Tác Động

1. **Nguyên tắc dọn sau khi chốt**:
   - Sau khi Owner nghiệm thu chốt nhân vật, item, map hoặc đợt refactor: **xóa toàn bộ file demo `/work`, `review/`, ảnh mẫu thừa, log cũ không tham chiếu và script vá/test 1 lần** (`fix_*`, `rebuild_*`, `regenerate_*`...).
   - Chỉ giữ lại trong `tools/pipeline/` các script builder tái sử dụng phục vụ pipeline chính và trong `docs/` các biên nhận/contract đang được test & `roster.json` tham chiếu.
   - Toàn bộ prefab/tài nguyên phải trỏ thẳng về đường dẫn chính thức (`res://scenes/...`, `res://assets/...`), không giữ proxy di sản trong `tests/`.
2. **Cổng Kiểm Tra Tác Động Bắt Buộc Trước Khi Xóa**:
   - Trước khi xóa bất kỳ file/thư mục nào thuộc codebase: **grep toàn bộ `tests/`, `scenes/`, `server/`, `tools/`, `cloudflare/`, `loop.sh`, `ci.yml`, `assets/roster.json`, `export_presets.cfg`**.
   - **0 tham chiếu (không ảnh hưởng pipeline/test)** → được phép dọn dẹp theo đúng Hiến pháp và xác minh lại bằng `./loop.sh test`.
   - **Có tham chiếu / ảnh hưởng pipeline hoặc test** → **BẮT BUỘC dừng, báo rõ danh sách ảnh hưởng cho Owner và chỉ xóa khi Owner xác nhận rõ ràng**.

---

## `[PIPE-PRE-BETA]` Mốc Chuyển Tiếp Build/Test → Beta & Thương Mại Hóa

- **Giai đoạn Build/Test hiện tại (`0đ`)**:
  - Client Mobile/Web: 100% Godot 4.7.2 + GDScript (`GL Compatibility`, không dùng `GDExtension`, không đóng binary Rust vào game).
  - Server online nhiều client `0đ`: Cloudflare Staging (`ZoneRoomDO` trong `cloudflare/alpha-staging/src/worker.js`) + `server/headless_zone_server.gd` cho test tự động 2 client & dev local — **cả hai + Client đồng bộ cùng nguồn `assets/config/character_balance.json`**.
  - Tài khoản nội bộ alpha (`vinhadmin`, `thaiadmin`), **tạm chưa bật** xác thực Gmail bắt buộc và chặn IP `JP`/`VN`.
- **Mốc mở Beta / Thương mại hóa (Bắt buộc bật trước khi phát hành công khai)**:
  1. Gỡ tài khoản ngoại lệ alpha; bật bắt buộc xác thực Gmail 100% trên Supabase Auth (`email_confirmed`).
  2. Bật rule Cloudflare WAF GeoIP: **`JP`** chặn cứng 100% (tìm kiếm/tải về/Client/Server); **`VN`** chặn tìm kiếm & tải về nhưng mở kết nối Game Client/Server.
  3. Khi scale sau Beta (`700` khu / `35,000` thực thể hoặc server `p99 > 25 ms @ 20Hz`): chuyển Game Server lên **VPS chạy Rust Core (`engines/rust_combat_sim`)** giữ nguyên Client Godot & `NetworkTransport`.

---

## `[MODULE-MAP]` Bản Đồ Module Mã Nguồn

| Miền lỗi / Tính năng | File chính | Ghi chú kiểm thử |
| :--- | :--- | :--- |
| Khởi động / Login / Loading | `scenes/AppStartup.gd`, `scenes/ui/LoginScreen.gd`, `scenes/ui/DragonBallLoadingOverlay.gd` | `tests/test_alpha_login_and_sync.gd` |
| Điều phối Sân Tập (Facade) | `scenes/ArenaSandbox.gd` | `tests/test_arena_sandbox.gd` |
| Địa hình, va chạm bậc & dốc | `scenes/runtime/TerrainGeometry.gd` | `tests/test_arena_sandbox.gd`, `tests/test_antamina_genki_cell_arena.gd` |
| Camera theo nhân vật & rung | `scenes/runtime/CameraFollowController.gd` | `tests/test_arena_sandbox.gd` |
| Chuyển map & cổng chạm | `scenes/runtime/MapPortalController.gd` | `tests/test_antamina_genki_cell_arena.gd` |
| Cầu nối mạng Alpha & Reconnect | `scenes/runtime/AlphaNetworkBridge.gd`, `scenes/net/*.gd` | `tests/test_headless_two_clients.gd`, `tests/test_alpha_login_and_sync.gd` |
| Chiến đấu thực chiến & Bảng chỉ số | `scenes/runtime/FieldCombatManager.gd`, `scenes/runtime/CombatBalanceRegistry.gd`, `assets/config/character_balance.json` | `tests/test_arena_sandbox.gd`, `tests/test_antamina_genki_cell_arena.gd` |
| Đồng bộ snapshot & remote players | `scenes/runtime/ZoneSnapshotSync.gd` | `tests/test_headless_two_clients.gd`, `tests/test_arena_sandbox.gd` |
| Tướng chính (Goku / Tapion) | `scenes/SaiyanHeroFighter2D.gd`, `scenes/TapionHeroFighter2D.gd` | `tests/test_antamina_genki_cell_arena.gd` |
| Server Staging & Local Test | `cloudflare/alpha-staging/src/worker.js`, `server/headless_zone_server.gd` | `tests/test_headless_two_clients.gd`, `tests/test_worker_do_parity.mjs` |
| Localhost Human Test & Balance UI | `tools/preview/server.py`, `tools/preview/index.html`, `tools/preview/static/*` | `tests/test_governance_and_preview.py`, `tests/test_frontend_wasm_e2e.mjs` |
| Lõi Rust Pha 2 & WASM 60Hz | `engines/rust_combat_sim/src/lib.rs` | `cargo test` |
