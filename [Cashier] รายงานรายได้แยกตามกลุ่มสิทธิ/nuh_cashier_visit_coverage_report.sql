-- DROP FUNCTION public.nuh_cashier_visit_coverage_report(timestamptz, timestamptz);

CREATE OR REPLACE FUNCTION public.nuh_cashier_visit_coverage_report(p_start_datetime timestamp with time zone, p_end_datetime timestamp with time zone)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $function$
DECLARE
    result jsonb;
BEGIN

WITH data AS (
    SELECT
        CASE 
            WHEN cu.an IS NULL THEN 'OPD'
            ELSE 'IPD'
        END AS patient_type,

        CASE
            WHEN EXTRACT(HOUR FROM v.created_at AT TIME ZONE 'Asia/Bangkok') BETWEEN 8 AND 16
            THEN 'AT'
            ELSE 'ET'
        END AS visit_time,

        ip.name AS insurance_name,
        cu.budget_limit

    FROM visit v
    JOIN coverage_usage cu 
        ON cu.vn = v.vn 
       AND cu.deleted_at IS NULL

    LEFT JOIN insurance_plan ip 
        ON ip.id = cu.insurance_plan_id

    WHERE v.created_at >= p_start_datetime
      AND v.created_at <= p_end_datetime
)

SELECT jsonb_build_object(
    'meta', jsonb_build_object(
        'report_name','รายงานสรุปรายได้ OPD/IPD',
        'start_datetime', p_start_datetime,
        'end_datetime', p_end_datetime,
        'generated_at', now()
    ),
    'content', COALESCE(jsonb_agg(row_to_json(t)), '[]'::jsonb)
)
INTO result
FROM (
    SELECT
        patient_type,
        visit_time,
        insurance_name,
        SUM(budget_limit) AS amount
    FROM data
    GROUP BY patient_type, visit_time, insurance_name
    ORDER BY patient_type, visit_time, insurance_name
) t;

RETURN result;

END;
$function$
;
