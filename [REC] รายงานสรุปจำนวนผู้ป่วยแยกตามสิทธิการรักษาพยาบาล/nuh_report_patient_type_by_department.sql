-- DROP FUNCTION public.nuh_report_patient_type_by_department(timestamptz, timestamptz);

CREATE OR REPLACE FUNCTION public.nuh_report_patient_type_by_department(p_start_ts timestamp with time zone, p_end_ts timestamp with time zone)
 RETURNS jsonb
 LANGUAGE plpgsql
AS $function$
DECLARE
    result jsonb;
BEGIN

WITH visit_data AS (
    SELECT 
        v.vn,
        v.hn,
        v.created_at,
        v.latest_status_code,
        ip.name AS insurance_name,
        CASE 
            WHEN v.created_at = (
                SELECT MIN(v2.created_at)
                FROM visit v2
                WHERE v2.hn = v.hn
            ) THEN 'ผู้ป่วยใหม่'
            ELSE 'ผู้ป่วยเก่า'
        END AS patient_type
    FROM visit v
    JOIN coverage_usage cu 
        ON v.vn = cu.vn
    LEFT JOIN insurance_plan ip 
        ON ip.id = ANY(v.insurance_plan_ids)
    WHERE v.latest_status_code = 'completed'
      AND v.created_at >= p_start_ts
      AND v.created_at <= p_end_ts
)

SELECT jsonb_build_object(
    'meta', jsonb_build_object(
        'start_timestamp', p_start_ts,
        'end_timestamp', p_end_ts,
        'total_records', (SELECT COUNT(*) FROM visit_data),
        'report_name', 'รายงานประเภทผู้ป่วย (ใหม่/เก่า)'
    ),
    'content',
    COALESCE(
        (
            SELECT jsonb_agg(
                jsonb_build_object(
                    'vn', vn,
                    'hn', hn,
                    'visit_datetime', created_at,
                    'status_code', latest_status_code,
                    'insurance_plan', insurance_name,
                    'patient_type', patient_type
                )
                ORDER BY created_at DESC
            )
            FROM visit_data
        ),
        '[]'::jsonb
    )
)
INTO result;

RETURN result;

END;
$function$
;
