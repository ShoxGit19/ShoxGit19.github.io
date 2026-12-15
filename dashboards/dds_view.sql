-- ============================================================================
-- Daily extract for the IATA DDS file
-- One row per ticket coupon booked on the report date.
-- The Python builder (dds_build.py) turns this view into the fixed-width file.
--
-- To run for another day, change the date in the `params` CTE.
-- Table names are generic: the schema is simplified for this portfolio.
-- ============================================================================
CREATE OR REPLACE VIEW mart.dds_daily_extract AS
WITH params AS (
    SELECT DATE '2026-12-10' AS report_date
),

-- Latest booking row for every passenger and segment
booking AS (
    SELECT DISTINCT ON (TRIM(pnr), TRIM(eticket), passenger, segment)
           TRIM(pnr)     AS pnr,
           TRIM(eticket) AS eticket,
           passenger, segment, booking_date_utc, departure_date_utc,
           journey_type, flight, pax_type, class, fare_class, fare_rule_name,
           inward_airport, onward_airport, status, currency
    FROM raw.booking_detail
    WHERE booking_date_utc::date = (SELECT report_date FROM params)
    ORDER BY TRIM(pnr), TRIM(eticket), passenger, segment, booking_date_utc DESC
),

-- Sales channel of a booking: the one used most often for that PNR
origin_top AS (
    SELECT DISTINCT ON (pnr) pnr, sales_channel
    FROM (
        SELECT pnr, sales_channel,
               COUNT(*) OVER (PARTITION BY pnr, sales_channel) AS cnt
        FROM raw.booking_origin
    ) s
    ORDER BY pnr, cnt DESC, sales_channel
),

-- Payment and fare amounts per ticket
agent_payment AS (
    SELECT DISTINCT ON (TRIM(pnr), split_part(TRIM(eticket), '-', 1))
           TRIM(pnr)                          AS pnr,
           split_part(TRIM(eticket), '-', 1)  AS eticket,
           transaction_date, route, currency_code, payment_amount,
           fare, fee, tax, ancillary, commission, discount,
           agent_name, agent_code,
           LEFT(agent_code::text, 3)          AS first_code
    FROM raw.agent_payments
    WHERE transaction_date::date = (SELECT report_date FROM params)
    ORDER BY TRIM(pnr), split_part(TRIM(eticket), '-', 1), transaction_date
),

-- Cancellation penalties per ticket
penalty_amount AS (
    SELECT TRIM(pnr)                              AS pnr,
           split_part(TRIM(e_ticket), '.', 1)     AS e_ticket,
           SUM(amount)                            AS amount
    FROM raw.revenue_tax
    WHERE charge_type::text LIKE '%CNX'
      AND amount IS NOT NULL
      AND amount <> 0
    GROUP BY TRIM(pnr), split_part(TRIM(e_ticket), '.', 1)
),

-- Coupon status and point of sale per ticket
agent_segment AS (
    SELECT DISTINCT ON (TRIM(s.pnr), TRIM(s.eticket))
           TRIM(s.pnr)                              AS pnr,
           TRIM(s.eticket)                          AS eticket,
           s.transaction_date,
           s.et_coupon_status,
           s.external_agent_iata_code,
           LEFT(s.external_point_of_sale::text, 3)  AS location,
           ota.iata_code                            AS iata_code_ota
    FROM raw.agent_segments s
    LEFT JOIN mart.ota_agents ota ON ota.agent_code::text = s.agent_code::text
    WHERE s.external_point_of_sale IS NOT NULL
      AND s.transaction_date::date = (SELECT report_date FROM params)
    ORDER BY TRIM(s.pnr), TRIM(s.eticket), s.transaction_date DESC
),

-- Flight schedule: skip cancelled flights
flight_details AS (
    SELECT DISTINCT ON (flight, departure_date_utc)
           flight, departure_airport, arrival_airport,
           departure_date_utc, departure_date_lt,
           arrival_date_utc, arrival_date_lt,
           operation_type, aircraft_type, tail_number, status
    FROM raw.flight_details
    WHERE status::text <> 'Cancel'
    ORDER BY flight, departure_date_utc, status DESC
),

-- Country of the transaction
transaction_country AS (
    SELECT TRIM(pnr) AS pnr, MAX(iso_country::text) AS iso_country
    FROM raw.transaction_countries
    GROUP BY TRIM(pnr)
),

-- Reference fares, used when a ticket was issued with a zero fare
flight_prices AS (
    SELECT DISTINCT route, fare FROM ref.flight_prices
),

-- Airport to country
iata_location AS (
    SELECT iata_code, iso_country FROM ref.iata_airports
),

-- Agent office (first three letters of the agent code) to country
city_country (city, iso_country) AS (
    VALUES ('AER','RU'), ('KHV','RU'), ('KZN','RU'), ('OVB','RU'), ('VVO','RU'),
           ('KGD','RU'), ('LED','RU'), ('MOW','RU'), ('MRV','RU'), ('ROV','RU'),
           ('AZN','AZ'), ('GYD','AZ'),
           ('ALA','KZ'), ('TSE','KZ'),
           ('BSZ','KG'), ('FRU','KG'), ('OSS','KG'),
           ('BHK','UZ'), ('KSQ','UZ'), ('UGC','UZ'), ('FEG','UZ'), ('NCU','UZ'),
           ('SKD','UZ'), ('TAS','UZ'), ('TMJ','UZ'), ('NMA','UZ'),
           ('KUT','GE'), ('TBS','GE'),
           ('BKK','TH'), ('DEL','IN'), ('DYU','TJ'), ('CAN','CN'), ('DXB','AE'),
           ('IST','TR'), ('ICN','KR'), ('HKG','HK'), ('NHA','VN'), ('TLV','IL')
),

-- Everything joined together, one row per coupon
final_data AS (
    SELECT b.pnr, b.eticket, b.passenger, b.segment, b.currency,
           b.booking_date_utc, b.departure_date_utc, b.class, b.flight,
           b.pax_type, b.fare_class,
           fd.departure_airport, fd.arrival_airport,
           b.fare_rule_name, b.journey_type, b.status,
           o.sales_channel,
           ap.route,

           -- Zero-fare tickets: fall back to the reference fare in USD
           -- (adult 100%, child 75%, infant 25%)
           CASE WHEN ap.fare = 0 THEN 'USD' ELSE ap.currency_code END AS currency_code,
           CASE
               WHEN ap.fare = 0 AND b.pax_type::text = 'ADT' THEN fp.fare::numeric
               WHEN ap.fare = 0 AND b.pax_type::text = 'CHD' THEN fp.fare::numeric * 0.75
               WHEN ap.fare = 0 AND b.pax_type::text = 'INF' THEN fp.fare::numeric * 0.25
               ELSE ap.fare
           END AS fare,

           ap.fee, ap.tax, ap.ancillary, ap.commission, ap.discount,
           ap.payment_amount, ap.agent_name, ap.agent_code,
           ags.et_coupon_status AS coupon_status,
           ags.transaction_date,
           fd.departure_date_lt, fd.arrival_date_utc, fd.arrival_date_lt,
           fd.operation_type, fd.aircraft_type, fd.tail_number,

           -- Agent IATA code: OTA list first, then the code sent by the
           -- external agent, then the agent code itself
           CASE
               WHEN ags.iata_code_ota IS NOT NULL THEN ags.iata_code_ota
               WHEN ags.external_agent_iata_code IS NOT NULL
                    AND ags.external_agent_iata_code::text <> '-' THEN ags.external_agent_iata_code
               WHEN ota.iata_code IS NOT NULL THEN ota.iata_code
               ELSE ap.agent_code
           END AS iata_code,
           ota.iata_code AS ota_iata,
           ags.location  AS first_code,

           -- Country: transaction country first, then agent office
           COALESCE(tc.iso_country, cc.iso_country) AS iso_country,
           ia.iso_country AS iso_country1,
           pa.amount,

           -- Fare class code, e.g. "Y/O" + OneWay -> "OOW"
           regexp_replace(COALESCE(b.class::text, ''), '.*/', '') ||
           CASE COALESCE(b.journey_type, '')
               WHEN 'OneWay'     THEN 'OW'
               WHEN 'Return'     THEN 'RT'
               WHEN 'Multi City' THEN 'OW'
               ELSE b.journey_type::text
           END AS fare_class1
    FROM booking b
    LEFT JOIN origin_top          o   ON b.pnr = o.pnr::text
    JOIN      agent_payment       ap  ON b.pnr = ap.pnr AND b.eticket = ap.eticket
    LEFT JOIN agent_segment       ags ON ap.pnr = ags.pnr AND ap.eticket = ags.eticket
    LEFT JOIN flight_details      fd  ON b.flight::text = fd.flight::text
                                     AND b.departure_date_utc = fd.departure_date_utc
    LEFT JOIN transaction_country tc  ON b.pnr = tc.pnr
    LEFT JOIN city_country        cc  ON cc.city = ap.first_code
    LEFT JOIN flight_prices       fp  ON ap.route::text = fp.route
    LEFT JOIN penalty_amount      pa  ON ap.eticket = pa.e_ticket AND ap.pnr = pa.pnr
    LEFT JOIN iata_location       ia  ON ags.location = ia.iata_code
    LEFT JOIN mart.ota_agents     ota ON ap.agent_code::text = ota.agent_code::text
    WHERE b.booking_date_utc::date = (SELECT report_date FROM params)
)

SELECT cd.pnr, cd.eticket, cd.passenger, cd.segment, cd.currency,
       cd.booking_date_utc, cd.departure_date_utc, cd.class, cd.flight,
       cd.pax_type, cd.fare_class, cd.departure_airport, cd.arrival_airport,
       cd.fare_rule_name, cd.journey_type, cd.status, cd.route,
       cd.currency_code, cd.fare, cd.fee, cd.tax, cd.ancillary, cd.commission,
       cd.discount, cd.payment_amount, cd.agent_name, cd.agent_code,
       cd.coupon_status, cd.transaction_date, cd.departure_date_lt,
       cd.arrival_date_utc, cd.arrival_date_lt, cd.operation_type,
       cd.aircraft_type, cd.tail_number, cd.iata_code, cd.ota_iata,
       cd.first_code, cd.iso_country, cd.iso_country1, cd.amount,
       cd.fare_class1,
       grp.a_code,
       grp.s_ch AS sales_channel,

       -- 1 = the agent belongs in the DDS file
       CASE
           WHEN grp.a_code IS NOT NULL THEN 1
           WHEN cd.agent_code::text !~ '^[a-zA-Z]' THEN 1
           ELSE 0
       END AS check_agent
FROM final_data cd
LEFT JOIN mart.agent_groups grp ON cd.agent_code::text = grp.a_code::text
WHERE cd.booking_date_utc::date = (SELECT report_date FROM params)
  -- GDS bookings are only kept when the agent code is numeric
  AND NOT (cd.sales_channel::text = 'GDS' AND cd.iata_code::text !~ '^[0-9]+$')
  AND cd.departure_airport IS NOT NULL;
