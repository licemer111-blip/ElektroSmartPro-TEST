-- Author ES hours for the shared catalog and the global dictionary.
-- One fitter, wall chaser. The chase is its own line, the cable is its own line.
-- A flush socket is the mechanism in a ready hole, not the hole and not the cable.
-- Personal rows (user_id IS NOT NULL) are left alone.
-- Run in the ELEKTROSMART LIVE SQL editor. Do not use supabase db push.

UPDATE catalog_items SET labor_norm_rbh = 0.45
WHERE user_id IS NULL AND name IN (
  'Gniazdo 230V p/t pojedyncze',
  'Gniazdo p/t pojedyncze'
);

UPDATE catalog_items SET labor_norm_rbh = 0.55
WHERE user_id IS NULL AND name IN (
  'Gniazdo 230V p/t podwójne',
  'Gniazdo p/t podwójne'
);

UPDATE catalog_items SET labor_norm_rbh = 0.45
WHERE user_id IS NULL AND name IN (
  'Łącznik pojedynczy p/t',
  'Łącznik pojedynczy'
);

UPDATE catalog_items SET labor_norm_rbh = 0.54
WHERE user_id IS NULL AND name IN (
  'Łącznik schodowy p/t',
  'Łącznik świecznikowy p/t'
);

UPDATE catalog_items SET labor_norm_rbh = 0.14
WHERE user_id IS NULL AND name IN (
  'Bruzdowanie w cegle',
  'Kucie bruzd w ścianie (cegła/bloczki)'
);

UPDATE catalog_items SET labor_norm_rbh = 0.28
WHERE user_id IS NULL AND name IN (
  'Bruzdowanie w betonie',
  'Kucie bruzd w ścianie (beton)'
);

UPDATE catalog_items SET labor_norm_rbh = 0.08
WHERE user_id IS NULL AND name = 'Bruzdowanie w gazobetonie';

UPDATE catalog_items SET labor_norm_rbh = 0.45
WHERE user_id IS NULL AND name = 'Bruzdowanie w żelbecie';

UPDATE catalog_items SET labor_norm_rbh = 0.13
WHERE user_id IS NULL AND name = 'Układanie przewodu YDYp 3×1.5';

UPDATE catalog_items SET labor_norm_rbh = 0.16
WHERE user_id IS NULL AND name = 'Układanie przewodu YDYp 3×2.5';

UPDATE catalog_items SET labor_norm_rbh = 0.22
WHERE user_id IS NULL AND name = 'Układanie kabla YKY 5×16';

INSERT INTO es_dictionary
  (keyword, knr_ref, label, type, is_composite, composite_refs, labor_norm_rbh, unit, category, confidence_weight)
VALUES
  ('gniazdko', 'KNR 5-08 0401', 'Punkt gniazda 230V', 'robocizna', false, NULL, 0.45, 'szt', 'osprzet', 2.0),
  ('punkt gniazda', 'KNR 5-08 0401', 'Punkt gniazda 230V', 'robocizna', false, NULL, 0.45, 'szt', 'osprzet', 2.0),
  ('kontakt', 'KNR 5-08 0401', 'Kontakt 230V', 'robocizna', false, NULL, 0.45, 'szt', 'osprzet', 1.6),
  ('wlacznik swiatla', 'KNR 5-08 0501', 'Włącznik oświetlenia', 'robocizna', false, NULL, 0.45, 'szt', 'osprzet', 2.0),
  ('rcbo', 'ES-APP-RCBO', 'Wyłącznik różnicowo-nadprądowy RCBO', 'robocizna', false, NULL, 0.40, 'szt', 'aparatura', 2.0),
  ('podlaczenie plyty indukcyjnej', 'ES-AGD-01', 'Podłączenie płyty indukcyjnej', 'robocizna', false, NULL, 0.80, 'szt', 'agd', 2.0),
  ('podlaczenie piekarnika', 'ES-AGD-02', 'Podłączenie piekarnika', 'robocizna', false, NULL, 0.55, 'szt', 'agd', 2.0),
  ('podlaczenie zmywarki', 'ES-AGD-03', 'Podłączenie zmywarki lub pralki', 'robocizna', false, NULL, 0.40, 'szt', 'agd', 2.0),
  ('strobowanie betonu', 'KNR 5-08 0103', 'Bruzdowanie w betonie', 'robocizna', false, NULL, 0.28, 'mb', 'bruzdowanie', 2.0),
  ('strobowanie cegly', 'KNR 5-08 0101', 'Bruzdowanie w cegle', 'robocizna', false, NULL, 0.14, 'mb', 'bruzdowanie', 2.0)
ON CONFLICT (keyword_normalized) DO UPDATE SET
  knr_ref = EXCLUDED.knr_ref,
  label = EXCLUDED.label,
  labor_norm_rbh = EXCLUDED.labor_norm_rbh,
  unit = EXCLUDED.unit,
  category = EXCLUDED.category,
  confidence_weight = EXCLUDED.confidence_weight
WHERE es_dictionary.user_id IS NULL;

UPDATE es_dictionary SET labor_norm_rbh = 0.45, unit = 'szt'
WHERE user_id IS NULL AND keyword_normalized IN (
  'montaz gniazda',
  'montaz gniazda 230v',
  'gniazdo pojedyncze'
);

UPDATE es_dictionary SET labor_norm_rbh = 0.55, unit = 'szt'
WHERE user_id IS NULL AND keyword_normalized IN (
  'gniazdo podwojne',
  'montaz gniazda podwojnego'
);

UPDATE es_dictionary SET labor_norm_rbh = 0.14, unit = 'mb'
WHERE user_id IS NULL AND keyword_normalized IN (
  'kucie bruzdy',
  'bruzdowanie w cegle'
);

UPDATE es_dictionary SET labor_norm_rbh = 0.28, unit = 'mb'
WHERE user_id IS NULL AND keyword_normalized = 'bruzdowanie w betonie';
