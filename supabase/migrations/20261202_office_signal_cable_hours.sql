-- Dictionary rows for DALI were inserted again as 3.80 rbh per 100 mb
-- after the earlier divide-by-100 fix. A metre then priced at 0.038 h
-- (~4 zł) or, after a second divide, 0.008 h. Convert leftover 100 mb
-- rows once, then put signal cable on the same hour as a thin power cable.

UPDATE es_dictionary
SET
  labor_norm_rbh = ROUND((labor_norm_rbh / 100.0)::numeric, 4),
  unit = 'mb'
WHERE lower(replace(coalesce(unit, ''), ' ', '')) IN ('100mb', '100m')
  AND labor_norm_rbh > 0.5;

UPDATE es_dictionary
SET
  labor_norm_rbh = 0.08,
  unit = 'mb'
WHERE lower(replace(coalesce(unit, ''), ' ', '')) IN ('mb', 'm', '100mb', '100m')
  AND labor_norm_rbh < 0.05
  AND (
    keyword ILIKE '%dali%'
    OR keyword ILIKE '%yntksy%'
    OR keyword ILIKE '%ytksy%'
    OR keyword ILIKE '%magistral%'
  );
