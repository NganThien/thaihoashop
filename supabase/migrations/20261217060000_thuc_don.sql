-- =====================================================================
--  THÁI HÒA SHOP - MIGRATION 3: THỰC ĐƠN THẬT
--  Xóa món mẫu + nhóm mẫu của migration 1, thêm thực đơn theo 2 tờ menu.
--
--  Áp dụng: npx supabase db push   (xem README, mục "Cập nhật cơ sở dữ liệu")
--  hoặc dán toàn bộ file vào Supabase > SQL Editor > Run.
--
--  - Hóa đơn cũ KHÔNG bị đụng tới. Món mẫu đã có trong hóa đơn thì không xóa
--    được (để hóa đơn còn đúng) nên chỉ chuyển sang "ẩn".
--  - Món mẫu bạn đã tự sửa tên/giá/đơn vị/ảnh được coi là món thật: giữ nguyên.
--  - Chạy lại không tạo món trùng.
--  ĐÃ ÁP DỤNG LÊN SUPABASE THÌ KHÔNG SỬA FILE NÀY - đổi giá/tên món thì sửa
--  trong màn hình "Món" trên web.
-- =====================================================================
do $$
declare
  v_sample_ids bigint[];
  v_base       integer;
begin
  -- -------------------------------------------------------------------
  -- 1. XÓA MÓN MẪU
  -- -------------------------------------------------------------------
  select coalesce(array_agg(p.id), '{}')
    into v_sample_ids
  from public.products p
  left join public.categories c on c.id = p.category_id
  join (values
    ('Cà phê đen',    20000, 'ly'),
    ('Cà phê sữa',    25000, 'ly'),
    ('Bạc xỉu',       28000, 'ly'),
    ('Trà đá',         5000, 'ly'),
    ('Trà chanh',     15000, 'ly'),
    ('Nước cam',      30000, 'ly'),
    ('Bánh mì thịt',  25000, 'cái'),
    ('Bánh mì ốp la', 20000, 'cái'),
    ('Xôi gà',        30000, 'phần'),
    ('Mì xào bò',     40000, 'phần'),
    ('Nước suối',     10000, 'chai'),
    ('Bánh quy',      15000, 'gói'),
    ('Hạt điều rang', 280000, 'kg')
  ) as s(name, price, unit)
    on s.name = p.name and s.price = p.price and s.unit = p.unit
  where p.image_url is null
    and (c.id is null or c.name in ('Đồ uống', 'Đồ ăn', 'Sản phẩm'));

  -- Chưa bán lần nào: xóa hẳn
  delete from public.products p
   where p.id = any (v_sample_ids)
     and not exists (select 1 from public.order_items oi where oi.product_id = p.id);

  -- Đã có trong hóa đơn: ẩn khỏi màn hình Tính tiền
  update public.products
     set is_active = false, category_id = null
   where id = any (v_sample_ids);

  -- Nhóm mẫu: chỉ xóa khi không còn món nào bên trong
  delete from public.categories c
   where c.name in ('Đồ uống', 'Đồ ăn', 'Sản phẩm')
     and not exists (select 1 from public.products p where p.category_id = c.id);

  -- -------------------------------------------------------------------
  -- 2. NHÓM MÓN (xếp sau các nhóm đang có, ví dụ "Mâm tiệc")
  -- -------------------------------------------------------------------
  select coalesce(max(sort_order), 0) into v_base from public.categories;

  insert into public.categories (name, sort_order)
  select n.name, v_base + n.ord
  from (values
    ( 1, 'Đặc sản núi rừng'),
    ( 2, 'Hải sản - Khai vị'),
    ( 3, 'Món xào - Món nóng'),
    ( 4, 'Món ăn kèm'),
    ( 5, 'Bia'),
    ( 6, 'Mì cay'),
    ( 7, 'Đồ ăn vặt'),
    ( 8, 'Trà sữa'),
    ( 9, 'Trà sữa đặc biệt'),
    (10, 'Trà hoa quả'),
    (11, 'Trà đào - Chanh'),
    (12, 'Cà phê'),
    (13, 'Sữa chua'),
    (14, 'Sinh tố'),
    (15, 'Soda')
  ) as n(ord, name)
  where not exists (
    select 1 from public.categories c where lower(trim(c.name)) = lower(n.name)
  )
  order by n.ord;

  -- -------------------------------------------------------------------
  -- 3. MÓN (giá VND)
  --    Món in gộp "A / B" trên menu được tách thành từng món riêng.
  --    Món in khoảng giá (20-25k, 60-70k) được tách theo từng mức giá.
  -- -------------------------------------------------------------------
  insert into public.products (name, price, unit, category_id)
  select m.name, m.price, m.unit, c.id
  from (values
    -- ===== TRỌNG NGÂN QUÁN =====
    ('Đặc sản núi rừng', 'Sóc xào sả ớt',      140000, 'phần'),
    ('Đặc sản núi rừng', 'Chuột nướng',        140000, 'phần'),
    ('Đặc sản núi rừng', 'Chuột xào sả ớt',    140000, 'phần'),
    ('Đặc sản núi rừng', 'Dúi xào sả ớt',      160000, 'phần'),
    ('Đặc sản núi rừng', 'Cá mát',             200000, 'phần'),
    ('Đặc sản núi rừng', 'Lợn giàng',          100000, 'phần'),
    ('Đặc sản núi rừng', 'Dế rang lá chanh',    70000, 'phần'),
    ('Đặc sản núi rừng', 'Chim cút nướng',     100000, 'phần'),

    ('Hải sản - Khai vị', 'Nộm sứa',           100000, 'phần'),
    ('Hải sản - Khai vị', 'Mực khô',           170000, 'phần'),
    ('Hải sản - Khai vị', 'Mực tươi hấp',      140000, 'phần'),
    ('Hải sản - Khai vị', 'Tôm hấp',           150000, 'phần'),
    ('Hải sản - Khai vị', 'Cá chỉ vàng',        50000, 'phần'),
    ('Hải sản - Khai vị', 'Gà ủ muối',          80000, 'phần'),

    ('Món xào - Món nóng', 'Lòng xào dưa',               140000, 'phần'),
    ('Món xào - Món nóng', 'Sách bò xào dưa, hành tây',  150000, 'phần'),
    ('Món xào - Món nóng', 'Lươn xào lá lốt',            130000, 'phần'),
    ('Món xào - Món nóng', 'Lươn om chuối đậu',          180000, 'phần'),
    ('Món xào - Món nóng', 'Ếch xào lá lốt',             140000, 'phần'),
    ('Món xào - Món nóng', 'Ếch chiên',                  140000, 'phần'),
    ('Món xào - Món nóng', 'Bò xào hành tây',            150000, 'phần'),
    ('Món xào - Món nóng', 'Kê gà',                      180000, 'phần'),

    ('Món ăn kèm', 'Dồi sụn',             10000, 'cái'),
    ('Món ăn kèm', 'Nem chua Thanh Hóa',  35000, 'chục'),
    ('Món ăn kèm', 'Nem thính',           60000, 'phần'),
    ('Món ăn kèm', 'Giò nóng',            85000, 'chục'),
    ('Món ăn kèm', 'Xoài xanh',           30000, 'phần'),
    ('Món ăn kèm', 'Dưa chuột',           30000, 'phần'),
    ('Món ăn kèm', 'Rau muống xào tỏi',   30000, 'phần'),
    ('Món ăn kèm', 'Rau khoai xào tỏi',   30000, 'phần'),
    ('Món ăn kèm', 'Lạc luộc',            30000, 'phần'),

    ('Bia', 'Bia Huda',             15000, 'lon'),
    ('Bia', 'Bia Sài Gòn',          15000, 'lon'),
    ('Bia', 'Bia Tiger',            20000, 'lon'),
    ('Bia', 'Bia hơi Sài Gòn',      35000, 'lít'),
    ('Bia', 'Bia Keng Sài Gòn 2L',  75000, 'keng'),

    -- ===== TIỆM MẸ CỐM =====
    ('Mì cay', 'Mì cay xúc xích cá viên',  35000, 'tô'),
    ('Mì cay', 'Mì cay xúc xích, bò',      40000, 'tô'),
    ('Mì cay', 'Mì cay hải sản',           40000, 'tô'),
    ('Mì cay', 'Mì cay thập cẩm',          50000, 'tô'),

    ('Đồ ăn vặt', 'Gà rán',                       30000, 'phần'),
    ('Đồ ăn vặt', 'Khoai tây chiên lắc phô mai',  30000, 'phần'),
    ('Đồ ăn vặt', 'Pizza gà',                     85000, 'cái'),
    ('Đồ ăn vặt', 'Pizza bò',                     85000, 'cái'),
    ('Đồ ăn vặt', 'Pizza xúc xích',               85000, 'cái'),
    ('Đồ ăn vặt', 'Nem chua rán',                 30000, 'phần'),
    ('Đồ ăn vặt', 'Lạp xưởng Hà Khẩu',            15000, 'phần'),
    ('Đồ ăn vặt', 'Khoai lang kén',               25000, 'phần'),
    ('Đồ ăn vặt', 'Cá viên chiên',                30000, 'phần'),
    ('Đồ ăn vặt', 'Ngô chiên bơ',                 30000, 'phần'),
    ('Đồ ăn vặt', 'Khoai môn Lệ Phố',             30000, 'phần'),
    ('Đồ ăn vặt', 'Xoài dầm bò khô',              30000, 'phần'),
    ('Đồ ăn vặt', 'Khô gà',                       30000, 'phần'),
    ('Đồ ăn vặt', 'Khô bò',                       30000, 'phần'),
    ('Đồ ăn vặt', 'Chân gà sả tắc (loại 60k)',    60000, 'phần'),
    ('Đồ ăn vặt', 'Chân gà sả tắc (loại 70k)',    70000, 'phần'),
    ('Đồ ăn vặt', 'Chân gà sốt Thái (loại 60k)',  60000, 'phần'),
    ('Đồ ăn vặt', 'Chân gà sốt Thái (loại 70k)',  70000, 'phần'),
    ('Đồ ăn vặt', 'Phô mai que',                   8000, 'phần'),
    ('Đồ ăn vặt', 'Hướng dương',                  10000, 'phần'),

    ('Trà sữa', 'Trà sữa truyền thống',             15000, 'ly'),
    ('Trà sữa', 'Trà sữa socola',                   20000, 'ly'),
    ('Trà sữa', 'Trà sữa matcha',                   20000, 'ly'),
    ('Trà sữa', 'Trà sữa dâu tây',                  20000, 'ly'),
    ('Trà sữa', 'Trà sữa bạc hà',                   20000, 'ly'),
    ('Trà sữa', 'Trà sữa việt quất',                20000, 'ly'),
    ('Trà sữa', 'Trà sữa nho',                      20000, 'ly'),
    ('Trà sữa', 'Trà sữa khoai môn',                20000, 'ly'),
    ('Trà sữa', 'Trà sữa đào',                      20000, 'ly'),
    ('Trà sữa', 'Trà sữa trân châu đường đen',      20000, 'ly'),
    ('Trà sữa', 'Sữa tươi trân châu đường đen',     30000, 'ly'),
    ('Trà sữa', 'Cacao dầm trân châu đường đen',    30000, 'ly'),
    ('Trà sữa', 'Matcha dầm trân châu đường đen',   30000, 'ly'),

    ('Trà sữa đặc biệt', 'Matcha latte',                 30000, 'ly'),
    ('Trà sữa đặc biệt', 'Khoai môn latte',              30000, 'ly'),
    ('Trà sữa đặc biệt', 'Cacao latte',                  30000, 'ly'),
    ('Trà sữa đặc biệt', 'Trà sữa kem trứng dừa nướng',  30000, 'ly'),
    ('Trà sữa đặc biệt', 'Sữa tươi trân châu kem trứng', 30000, 'ly'),
    ('Trà sữa đặc biệt', 'Sữa tươi matcha kem cheese',   30000, 'ly'),
    ('Trà sữa đặc biệt', 'Sữa tươi xoài, dâu matcha',    30000, 'ly'),
    ('Trà sữa đặc biệt', 'Trà sữa hạt dẻ đặc biệt',      30000, 'ly'),
    ('Trà sữa đặc biệt', 'Trà sữa khoai môn kem cheese', 30000, 'ly'),

    ('Trà hoa quả', 'Trà hoa quả nhiệt đới',  25000, 'ly'),
    ('Trà hoa quả', 'Trà mãng cầu',           25000, 'ly'),
    ('Trà hoa quả', 'Trà vải hoa hồng',       25000, 'ly'),
    ('Trà hoa quả', 'Trà dâu',                25000, 'ly'),
    ('Trà hoa quả', 'Trà lựu đỏ',             25000, 'ly'),
    ('Trà hoa quả', 'Trà đào thạch sữa',      25000, 'ly'),
    ('Trà hoa quả', 'Trà măng cụt tươi',      25000, 'ly'),
    ('Trà hoa quả', 'Trà ổi hồng',            25000, 'ly'),

    ('Trà đào - Chanh', 'Trà tắc',                       15000, 'ly'),
    ('Trà đào - Chanh', 'Trà chanh',                     15000, 'ly'),
    ('Trà đào - Chanh', 'Trà tắc hạt chia xí muội',      20000, 'ly'),
    ('Trà đào - Chanh', 'Trà chanh hạt chia xí muội',    20000, 'ly'),
    ('Trà đào - Chanh', 'Trà tắc nha đam',               20000, 'ly'),
    ('Trà đào - Chanh', 'Trà đào nha đam (loại 20k)',    20000, 'ly'),
    ('Trà đào - Chanh', 'Trà đào nha đam (loại 25k)',    25000, 'ly'),

    ('Cà phê', 'Cà phê đen đá',   15000, 'ly'),
    ('Cà phê', 'Cà phê nâu lắc',  15000, 'ly'),
    ('Cà phê', 'Bạc xỉu',         20000, 'ly'),
    ('Cà phê', 'Cà phê muối',     25000, 'ly'),
    ('Cà phê', 'Cacao nóng',      20000, 'ly'),
    ('Cà phê', 'Trà gừng',        20000, 'ly'),
    ('Cà phê', 'Sữa nóng',        20000, 'ly'),

    ('Sữa chua', 'Sữa chua đánh đá',         20000, 'ly'),
    ('Sữa chua', 'Sữa chua ô mai xí muội',   25000, 'ly'),
    ('Sữa chua', 'Sữa chua hoa quả',         25000, 'ly'),
    ('Sữa chua', 'Sữa chua nha đam',         25000, 'ly'),
    ('Sữa chua', 'Sữa chua chanh leo',       25000, 'ly'),
    ('Sữa chua', 'Sữa chua dâu tây',         25000, 'ly'),
    ('Sữa chua', 'Sữa chua vị quất',         25000, 'ly'),
    ('Sữa chua', 'Sữa chua vị ổi',           25000, 'ly'),
    ('Sữa chua', 'Sữa chua vị đào',          25000, 'ly'),

    ('Sinh tố', 'Sinh tố bơ',         30000, 'ly'),
    ('Sinh tố', 'Sinh tố chanh leo',  30000, 'ly'),
    ('Sinh tố', 'Sinh tố việt quất',  30000, 'ly'),
    ('Sinh tố', 'Sinh tố dâu tây',    30000, 'ly'),

    ('Soda', 'Soda việt quất',  15000, 'ly'),
    ('Soda', 'Soda dâu',        15000, 'ly'),
    ('Soda', 'Soda bạc hà',     15000, 'ly'),
    ('Soda', 'Soda nho',        15000, 'ly'),
    ('Soda', 'Soda vải',        15000, 'ly')
  ) as m(category, name, price, unit)
  -- "limit 1": phòng khi có 2 nhóm trùng tên thì món cũng không bị nhân đôi
  cross join lateral (
    select id from public.categories
    where lower(trim(categories.name)) = lower(m.category)
    order by id limit 1
  ) c
  where not exists (
    select 1 from public.products p
    where p.category_id = c.id and lower(trim(p.name)) = lower(m.name)
  );
end;
$$;
