-- 2026 Polish labor hours for the shared catalog.
-- Anchored so that 1 rbh × 100 zł gives a netto price inside the 2025/2026 market band.
-- Chase is its own line. Cable laying is its own line. The socket hour is the device in a ready hole.
-- Personal rows are left alone.
-- Paste into ELEKTROSMART LIVE. Do not use supabase db push.

UPDATE catalog_items SET labor_norm_rbh = 0.40
WHERE user_id IS NULL AND name IN (
  'Gniazdo 230V p/t pojedyncze',
  'Gniazdo p/t pojedyncze',
  'Gniazdo natynkowe'
);

UPDATE catalog_items SET labor_norm_rbh = 0.50
WHERE user_id IS NULL AND name IN (
  'Gniazdo 230V p/t podwójne',
  'Gniazdo p/t podwójne'
);

UPDATE catalog_items SET labor_norm_rbh = 0.65
WHERE user_id IS NULL AND name = 'Gniazdo 230V IP44';

UPDATE catalog_items SET labor_norm_rbh = 0.35
WHERE user_id IS NULL AND name IN (
  'Łącznik pojedynczy p/t',
  'Łącznik pojedynczy'
);

UPDATE catalog_items SET labor_norm_rbh = 0.45
WHERE user_id IS NULL AND name = 'Łącznik schodowy p/t';

UPDATE catalog_items SET labor_norm_rbh = 0.40
WHERE user_id IS NULL AND name = 'Łącznik świecznikowy p/t';

UPDATE catalog_items SET labor_norm_rbh = 0.50
WHERE user_id IS NULL AND name = 'Łącznik krzyżowy p/t';

UPDATE catalog_items SET labor_norm_rbh = 0.30
WHERE user_id IS NULL AND name IN (
  'Bruzdowanie w cegle',
  'Kucie bruzd w ścianie (cegła/bloczki)'
);

UPDATE catalog_items SET labor_norm_rbh = 0.45
WHERE user_id IS NULL AND name IN (
  'Bruzdowanie w betonie',
  'Kucie bruzd w ścianie (beton)'
);

UPDATE catalog_items SET labor_norm_rbh = 0.05
WHERE user_id IS NULL AND name = 'Bruzdowanie w gazobetonie';

UPDATE catalog_items SET labor_norm_rbh = 0.65
WHERE user_id IS NULL AND name = 'Bruzdowanie w żelbecie';

UPDATE catalog_items SET labor_norm_rbh = 0.08
WHERE user_id IS NULL AND name = 'Układanie przewodu YDYp 3×1.5';

UPDATE catalog_items SET labor_norm_rbh = 0.09
WHERE user_id IS NULL AND name = 'Układanie przewodu YDYp 3×2.5';

UPDATE catalog_items SET labor_norm_rbh = 0.12
WHERE user_id IS NULL AND name = 'Układanie przewodu YDYp 5×2.5';

UPDATE catalog_items SET labor_norm_rbh = 0.15
WHERE user_id IS NULL AND name = 'Układanie kabla YKY 5×16';

UPDATE catalog_items SET labor_norm_rbh = 0.55
WHERE user_id IS NULL AND name = 'Punkt świetlny p/t';

UPDATE catalog_items SET labor_norm_rbh = 1.60
WHERE user_id IS NULL AND name = 'Gniazdo siłowe CEE 16A 5P';

UPDATE catalog_items SET labor_norm_rbh = 2.20
WHERE user_id IS NULL AND name = 'Gniazdo CEE 32A 5P';
