# Phân công công việc dự án RIFTBOUND

**Deadline hoàn thành MVP: 05/12/2026.**  
**Rà soát chung dự kiến: 06/12/2026.**

## 1. Nguyên tắc phân chia

Chia theo các phần trải nghiệm của game: **Explorer và trang bị**, **kẻ địch và trận chiến**, **khám phá Asterion và phiên chơi**. Mỗi người phụ trách trọn logic, giao diện, asset, SFX và đồng bộ mạng của phần mình, thay vì giao riêng toàn bộ network/UI/âm thanh cho một người.

| Thành viên | Phần việc chính | Cách kiểm thử không phải chờ người khác |
| --- | --- | --- |
| **A** | Nova, vũ khí, module, trang bị và nâng cấp | Phòng thử, bia bắn, vật phẩm và shop tạm |
| **B** | Enemy, Guardian, AI, encounter và phòng chiến đấu | Mục tiêu giả có vị trí/HP và lệnh gây sát thương thử |
| **C** | Dungeon, cốt truyện, luồng chơi, kết nối phiên và build | Nhân vật/phòng tạm và nút giả lập dọn phòng/Boss chết |

Đối tượng tạm chỉ dùng trong quá trình phát triển, phải được thay bằng hệ thống thật khi nghiệm thu. Mỗi người chịu trách nhiệm sửa lỗi phần mình trong bản tích hợp.

Nguồn thiết kế:

- [Báo cáo](../report/Báo_cáo_BTL1_LTG_1.tex): gameplay, cơ chế, cốt truyện, nội dung và tiêu chí nghiệm thu.
- [Slide GDD](../report/L01_Riftbound_GDD_slide.pdf): core loop, vũ khí, kẻ địch, dungeon và định hướng hình ảnh.

## 2. Thành viên A — Explorer, vũ khí và trang bị

**Mục tiêu:** hoàn thiện phần người chơi điều khiển, chiến đấu, thu thập trang bị và nâng cấp.

- **Nova và điều khiển:** di chuyển WASD, ngắm/bắn bằng chuột, nạp đạn, dash, Pulse Dash, tương tác E và mở trang bị bằng Tab. Phân biệt dash thông thường và Pulse Dash theo bộ phím đã chốt.
- **Physics và trạng thái người chơi:** va chạm tường/vật cản, HP, giáp, knockback, bất tử tạm thời, cooldown và chết; dùng quy ước sát thương chung với B.
- **Bốn vũ khí:** Pistol, Shotgun, Rifle, Burst Rifle; dữ liệu damage, fire rate, magazine, reload, projectile speed, spread; đạn người chơi và xử lý trúng đích.
- **Tám module:** hai Barrel, hai Magazine, hai Core, hai Trigger; kiểm tra slot tương thích, áp dụng và gỡ hiệu ứng khi thay linh kiện.
- **Inventory và loadout:** trang bị khởi đầu, nhặt/thay module, so sánh chỉ số và cập nhật vũ khí đang dùng.
- **Tài nguyên, vật phẩm và shop:** Scrap, giá mua, giao dịch, HP Cell, Shield Cell, Scrap Cache và trao thưởng theo kết quả encounter do B phát. C chỉ đặt vị trí shop/điểm nhận thưởng; A xử lý logic tương tác và giao dịch.
- **Nâng cấp giữa các lượt:** tính Data Shards theo kết quả, mở khóa lựa chọn khởi đầu, lưu/tải dữ liệu; phân biệt tài nguyên trong lượt và tài nguyên giữ lại sau lượt.
- **HUD chiến đấu:** HP/giáp, đạn, vũ khí, cooldown, Scrap và trạng thái đồng đội. A tự hoàn thiện giao diện HUD/Inventory và nối dữ liệu.
- **Asset và SFX:** sprite Nova theo hình tượng chiến binh không gian tham chiếu Warframe; sprite/icon vũ khí, tám module, vật phẩm; hiệu ứng và âm thanh bắn, reload, dash, trúng đòn, nhặt đồ.
- **Đồng bộ phần A:** input/chuyển động, hướng ngắm, bắn, HP, trang bị, vật phẩm và giao dịch. Host xác thực sát thương, cooldown, nhặt đồ và mua bán; tránh nhận thưởng hoặc tiêu tiền hai lần.
- **Kiểm thử riêng:** scene phòng thử với bia bắn để kiểm tra combat, bốn súng, tám module, shop và lưu tiến trình mà không cần AI/dungeon hoàn chỉnh.

**Bàn giao:** Nova, vũ khí/đạn, dữ liệu trang bị/vật phẩm, HUD/Inventory, shop, lưu nâng cấp và scene thử độc lập; chạy được trong chế độ đơn và co-op.

## 3. Thành viên B — Enemy, Guardian và encounter

**Mục tiêu:** hoàn thiện những gì người chơi đối đầu trong mỗi phòng, từ AI đến diễn biến trận Boss.

- **FSM và điều hướng:** phát hiện mục tiêu, tiếp cận/đuổi, tấn công, hồi phục, choáng, chết; tầm nhìn, cooldown và tìm đường quanh vật cản.
- **Melee Drone:** tiếp cận và đánh cận chiến đúng khoảng cách, tránh gây damage lặp ngoài dự kiến.
- **Ranger Drone:** giữ khoảng cách, bắn loạt và đổi vị trí khi bị áp sát; B làm đạn địch theo quy ước va chạm chung.
- **Brute Golem và Elite:** đòn lao có telegraph, di chuyển chậm/giáp dày; Elite là biến thể mạnh hơn từ kẻ địch hiện có.
- **Guardian:** ba phase theo HP, bắn vòng đạn, lao thẳng, gọi drone; chuyển phase, chết và phát thông báo Boss đã bị hạ.
- **Quy ước sát thương dùng chung:** B phụ trách bản tối thiểu để A/B thống nhất dữ liệu hit, phe, nhận damage, giảm HP, chống hit trùng và thông báo chết. Chốt sớm tại M1, không xây thêm hệ thống tổng quát ngoài nhu cầu.
- **Encounter:** cấu hình đợt địch, số lượng, điểm spawn an toàn và điều kiện dọn sạch; yêu cầu khóa/mở cửa thông qua trạng thái phòng của C. Phát kết quả encounter và thông tin thưởng để A xử lý tài nguyên/vật phẩm.
- **Prefab chiến đấu:** bố cục Combat, Elite và Boss Room; vật cản, tuyến né đạn, cửa và điểm spawn theo quy ước phòng của C. C phụ trách ghép đồ thị toàn dungeon.
- **Cân bằng:** HP/damage/tốc độ địch, hệ số co-op, mật độ và nhịp độ từng tầng; phối hợp A cân bằng damage–HP và thời gian trận chiến.
- **Asset và SFX:** sprite ba quái thường, Elite và Guardian; telegraph, đạn địch, hiệu ứng/âm thanh tấn công, bị đánh, chết và chuyển phase.
- **Đồng bộ phần B:** host điều khiển AI/chọn mục tiêu, spawn/despawn, HP, phase Boss và kết quả encounter. B tự hoàn thiện đồng bộ enemy, không giao lại toàn bộ cho C.
- **Kiểm thử riêng:** arena với mục tiêu giả và công cụ kích hoạt phase để kiểm tra mọi enemy/Boss trước khi có Nova hoặc dungeon thật.

**Bàn giao:** ba quái thường, Elite, Guardian, encounter, prefab chiến đấu, dữ liệu cân bằng và arena kiểm thử; chạy được trong chế độ đơn và co-op.

## 4. Thành viên C — Khám phá Asterion và luồng phiên chơi

**Mục tiêu:** hoàn thiện hành trình vào trạm, đi qua ba tầng, khám phá cốt truyện, đóng Rift và kết thúc lượt.

- **Kết nối phiên:** single-player/co-op hai người; Host/Join bằng ENet, lobby, Ready, bắt đầu/thoát trận và xử lý mất kết nối. Thống nhất quyền host và cách dùng đồng bộ để A/B triển khai phần mình.
- **Luồng màn hình:** Main Menu, Settings, Lobby, chọn loadout qua phần A cung cấp, vào dungeon, Victory/Defeat, Retry và Return to Base; lấy số liệu từ A/B để hiển thị kết quả.
- **Ghép dungeon:** một biome Abandoned Reactor, ba tầng khu tiếp cận/khu nghiên cứu/khu lõi, mỗi tầng 5–7 phòng; ghép prefab bán ngẫu nhiên, nhánh rủi ro/phần thưởng, đường đi hợp lệ và layout dự phòng.
- **Phòng/cửa/chuyển tầng:** scene phòng dùng chung, Spawn/Reward/Shop Room, điểm nối và trạng thái Locked/Combat/Cleared/ExitUnlocked. Dùng prefab chiến đấu của B khi có, trước đó dùng phòng tạm cùng quy ước.
- **Nối encounter và phần thưởng:** kích hoạt encounter B khi vào phòng, nhận kết quả để mở cửa; đặt shop và điểm thưởng A vào vị trí phù hợp, không viết lại AI hoặc giao dịch.
- **Data Logs:** viết ba nhật ký về mở Rift, vụ tấn công lõi và drone bị chiếm quyền; bố trí trên đường đi bắt buộc tại nơi an toàn. Làm bảng đọc, danh sách đã mở, lưu/đọc lại; dữ liệu riêng với phần nâng cấp của A.
- **Đóng Rift:** nhận thông báo Guardian chết để mở khóa thiết bị; xác thực tương tác, chuyển sang Sealed rồi phát Victory. Không yêu cầu đọc đủ nhật ký, không cho đóng trước khi hạ Boss. Thêm mở đầu/kết thúc dạng chữ theo cốt truyện.
- **Art môi trường:** tileset Asterion, cửa, trang trí, thiết bị Rift, điểm Data Logs và khu lõi bị phá hủy; cung cấp tileset sớm cho B, thống nhất grid/palette với A/B.
- **UI/âm thanh chung:** menu, lobby, nhật ký, mục tiêu và kết quả; ba BGM, SFX UI/Rift, quản lý âm lượng/rung màn hình/lưu cài đặt. A làm remap input, C cung cấp màn hình cài đặt.
- **Đồng bộ phần C:** layout/phòng hiện tại, cửa, chuyển tầng, Data Logs, Rift và kết quả. Bảng đọc chỉ mở trên máy tương tác, không tạm dừng co-op; nhật ký mở khóa cho cả đội và lưu trên từng máy.
- **Build:** xuất Windows/Linux, hướng dẫn chạy/kết nối, kiểm tra bản đóng gói trên máy khác. C quản lý đóng gói; A/B tự sửa lỗi phần mình.
- **Kiểm thử riêng:** nhân vật/phòng tạm và thông báo giả lập dọn phòng/Boss chết để kiểm tra chuyển tầng, nhật ký, Rift và kết quả mà không chờ combat thật.

**Bàn giao:** luồng chơi, dungeon, kết nối phiên, cốt truyện, menu/nhật ký/kết quả, môi trường và build; C không làm thay toàn bộ UI, SFX hoặc đồng bộ gameplay của A/B.

## 5. Các đầu nối cần thống nhất để làm song song

Chốt tại M1 bằng scene, signal và dữ liệu tối thiểu theo cách làm sẵn có của dự án. Đối tượng tạm phải tuân theo cùng quy ước với hệ thống thật.

| Đầu nối | Người phụ trách chính | Nội dung cần thống nhất |
| --- | --- | --- |
| **Sát thương/chết** | **B**, A xác nhận | Dữ liệu hit, phe/layer va chạm, nhận damage, bất tử và thông báo chết. Bàn giao tối thiểu trước **17/11/2026** để A dùng cho vũ khí. |
| **Phiên/quyền host** | **C**, A/B xác nhận | Tạo/join phiên, nhận diện người chơi, quyền mô phỏng và cách dùng đồng bộ. A/B tự làm trạng thái thuộc phần mình. |
| **Phòng/encounter** | **C** chốt phòng, **B** chốt encounter | Cửa/spawn, kích hoạt encounter, dọn phòng/Boss chết. C dùng encounter tạm, B dùng phòng/mục tiêu tạm. |
| **Loot/shop** | **A**, B/C xác nhận | Mã vật phẩm/module, yêu cầu tạo thưởng, quyền nhận đồ/giao dịch. B gửi kết quả trận; C đặt vị trí; A thực hiện trao thưởng/mua bán. |
| **Kết quả/lưu** | **C** phát kết quả, **A** xử lý nâng cấp | Thắng/thua và số liệu trận. A lưu Data Shards/mở khóa; C lưu nhật ký/cài đặt, không cùng sửa một phần dữ liệu lưu. |
| **Asset/audio** | **C** chốt grid/palette, cả ba xác nhận | Kích thước tile/sprite, màu co-op và cách phát âm thanh. Mỗi người làm asset/SFX phần mình; tổng SFX mục tiêu 12–18. |

**Quy tắc bàn giao:** mỗi phần có scene thử chạy được, dữ liệu mẫu và ghi chú cách ghép. Không chờ asset cuối mới lập trình, không đợi cuối dự án mới thử mạng, không giao một người sửa tất cả lỗi tích hợp.

## 6. Các mốc công việc

Các mốc là hạn hoàn thành đầu ra, không chia theo tuần. **05/12/2026 là hạn hoàn thành MVP**, không phải ngày bắt đầu tích hợp.

### M1 — Nền tảng để làm song song: 18/11/2026

- **A:** Nova tạm di chuyển/ngắm/bắn, một súng và bia nhận hit; chốt dữ liệu vũ khí/module/loot, HUD tối thiểu.
- **B:** arena, một enemy đuổi mục tiêu giả, nhận hit/chết; phần sát thương tối thiểu trước 17/11; cách báo encounter hoàn tất.
- **C:** phòng/cửa tạm, chuyển phòng, Host/Join hai máy với nhân vật tạm; bàn giao quy ước phòng, quyền host và grid/palette.
- **Cả nhóm:** ghép thử một nhân vật, enemy và phòng; xử lý khác biệt đầu nối.
- **Nghiệm thu:** ba scene thử chạy độc lập, hai máy kết nối được; ghi rõ quy ước sát thương, phòng, loot, lưu và network.

### M2 — Hệ thống cốt lõi hoạt động: 22/11/2026

- **A:** bốn vũ khí, dash/Pulse Dash, khung tám module, Inventory/HUD; thử đồng bộ chuyển động và bắn.
- **B:** ba quái thường, FSM, encounter và bản đầu Guardian; thử AI/HP/spawn trên hai máy.
- **C:** ba tầng bằng prefab tạm, lobby/menu, bảng nhật ký, Rift dùng điều kiện thử và đồng bộ chuyển phòng.
- **Cả nhóm:** ghép một phòng chiến đấu thật, nhận thưởng/thay module rồi đi tiếp.
- **Nghiệm thu:** hoàn thành một encounter; kiểm tra combat hai máy, không chỉ Host/Join. Mỗi người sửa lỗi thuộc hệ thống mình.

### M3 — Chơi đơn xuyên suốt, ghép luồng co-op chính: 26/11/2026

- **A:** tám module, ba vật phẩm, shop, Data Shards/mở khóa/lưu; asset nhân vật/vũ khí bản đầu.
- **B:** Elite, Guardian ba phase, prefab và độ khó theo tầng; thông báo dọn phòng/Boss chết đúng.
- **C:** dungeon dùng prefab thật, ba Data Logs/lưu nhật ký, đóng Rift, Victory/Defeat/Retry và môi trường Asterion.
- **Cả nhóm:** chơi hết chế độ đơn; thử toàn bộ luồng co-op và ghi trạng thái còn lệch để sửa ở M4.
- **Nghiệm thu:** lượt đơn đi qua ba tầng, hạ Guardian, đóng Rift; có luồng thất bại/chơi lại. Hai máy đi cùng luồng chính, danh sách lỗi có chủ sở hữu.

### M4 — Co-op hoàn chỉnh, dữ liệu nhất quán: 30/11/2026

- **A:** sửa sai lệch chuyển động/combat, HP, module, nhặt đồ, shop và lưu nâng cấp; chống thưởng/giao dịch trùng.
- **B:** sửa sai lệch AI, mục tiêu, spawn/despawn, HP, phase Boss và kết quả encounter.
- **C:** sửa sai lệch layout/cửa/chuyển tầng, nhật ký, Rift/kết quả và mất kết nối.
- **Cả nhóm:** hoàn thành lượt chơi hai máy, đảo vai host/client, kiểm tra dữ liệu sau khi mở lại game.
- **Nghiệm thu:** cùng tiến trình/kết quả, client không tự quyết định damage/loot, không nhân đôi vật phẩm, không đóng Rift trước khi hạ Guardian.

### M5 — Đủ nội dung và bản kiểm thử: 03/12/2026

- **A:** hoàn tất Nova, vũ khí/module/vật phẩm, HUD/Inventory, VFX/SFX và đổi phím; cân bằng vũ khí với B.
- **B:** hoàn tất sprite quái/Boss, telegraph, VFX/SFX, bố cục và nhịp combat; kiểm tra kẹt AI/đường né.
- **C:** hoàn tất môi trường, menu/nhật ký/kết quả, ba BGM, SFX UI/Rift, cài đặt và build thử.
- **Cả nhóm:** kiểm tra mục tiêu 60 FPS trên máy thử được ghi rõ, lượt chơi khoảng 10–20 phút và người mới hiểu điều khiển trong hai phút; ghi nguồn/giấy phép asset.
- **Nghiệm thu:** đủ nội dung MVP; danh sách lỗi có mức độ, người sửa và hạn sửa; dừng thêm tính năng mới.

### M6 — Chốt bản bàn giao: 05/12/2026

- **A:** chốt combat/trang bị/nâng cấp; xử lý lỗi mất tài nguyên, giao dịch và dữ liệu lưu.
- **B:** chốt enemy/Boss/encounter/prefab; xử lý lỗi kẹt phòng, không hạ được Boss hoặc không báo hoàn tất.
- **C:** chốt phiên/dungeon/cốt truyện/UI chung; xử lý lỗi chuyển tầng/Rift/mất kết nối; đóng gói Windows/Linux.
- **Cả nhóm:** kiểm tra lại single-player/co-op, máy khác, lưu/tải, hướng dẫn kết nối và demo; cập nhật báo cáo/slide theo bản thực tế.
- **Nghiệm thu:** chạy được từ menu đến thắng/thua, đủ nội dung chính, không còn lỗi chặn tiến trình/mất dữ liệu; lưu build bàn giao và ghi hạn chế còn lại.

## 7. Rà soát sau deadline

**Dự kiến 06/12/2026:** rà bản chốt ngày 05/12; không dùng mốc này để hoàn thành các tính năng MVP còn thiếu.

- **A kiểm tra phần B:** quái, Boss, telegraph, cảm giác chiến đấu và tương quan damage–HP.
- **B kiểm tra phần C:** dungeon, đường đi, Data Logs, Rift, thắng/thua và kết nối phiên.
- **C kiểm tra phần A:** điều khiển, bốn vũ khí, tám module, HUD/Inventory, shop và lưu nâng cấp.
- **Cả nhóm:** đảo host/client, chơi hết lượt, thoát/mất kết nối và mở lại game kiểm tra dữ liệu.
- **Kết quả rà soát:** phân loại lỗi chặn nghiệm thu, ảnh hưởng trải nghiệm hoặc hình thức; ghi người xử lý và thống nhất hạn sửa từng lỗi.
- **Tài liệu:** chốt báo cáo, slide và demo theo đúng build thực tế.
