USE uat;

/* 1C delivery analysis: combines own and contracted truck deliveries.
   Source documents: _Document385 and _Document360. */
;WITH D360_FINISH AS (
    SELECT _Document360_IDRRef AS DOCUMENT_ID,
           MAX(CASE WHEN _Fld2427 >= '39000101' THEN _Fld2427 END) AS FINISH_DATE
    FROM dbo._Document360_VT2395
    GROUP BY _Document360_IDRRef
), DELIVERY AS (
    SELECT CAST(DATEADD(YEAR,-2000,CASE WHEN d._Fld3310 >= '39000101' THEN d._Fld3310 END) AS DATE) AS start_date,
           CAST(DATEADD(YEAR,-2000,CASE WHEN d._Fld3309 >= '39000101' THEN d._Fld3309 END) AS DATE) AS finish_date,
           RTRIM(v._Description) AS truck, RTRIM(r._Description) AS direction,
           s._Fld3386 AS mileage, s._Fld3387 AS mileage_empty,
           COALESCE(NULLIF(RTRIM(s._Fld3380_S),N''),NULLIF(RTRIM(dep._Description),N'')) AS departure,
           COALESCE(NULLIF(RTRIM(s._Fld3381_S),N''),NULLIF(RTRIM(arr._Description),N'')) AS arrival,
           RTRIM(d._Number) AS number,
           COALESCE(NULLIF(RTRIM(tp._Description),N''),CASE RTRIM(gp._Description) WHEN N'Автовозы' THEN N'Автовоз' WHEN N'Контейнеровоз' THEN N'Контейнеровоз' WHEN N'1 - Седельные тягачи' THEN N'Контейнеровоз' ELSE RTRIM(gp._Description) END) AS type,
           N'Собственное' AS truck_owner, RTRIM(c._Description) AS carrier,
           COALESCE(NULLIF(LTRIM(RTRIM(cu._Description)),N''),N'Не указан') AS customer
    FROM dbo._Document385 d
    LEFT JOIN dbo._Document385_VT3377 s ON d._IDRRef=s._Document385_IDRRef
    LEFT JOIN dbo._Reference259 v ON d._Fld3353RRef=v._IDRRef
    LEFT JOIN dbo._Reference259 gp ON v._ParentIDRRef=gp._IDRRef
    LEFT JOIN dbo._Reference181 tp ON v._Fld7951RRef=tp._IDRRef
    LEFT JOIN dbo._Reference205 r ON s._Fld3403RRef=r._IDRRef
    LEFT JOIN dbo._Reference223 dep ON s._Fld3380_RRRef=dep._IDRRef
    LEFT JOIN dbo._Reference223 arr ON s._Fld3381_RRRef=arr._IDRRef
    LEFT JOIN dbo._Reference128 c ON d._Fld3331RRef=c._IDRRef
    LEFT JOIN dbo._Reference111 cu ON s._Fld3402RRef=cu._IDRRef
    UNION ALL
    SELECT CAST(DATEADD(YEAR,-2000,CASE WHEN d._Fld2310 >= '39000101' THEN d._Fld2310 END) AS DATE), CAST(DATEADD(YEAR,-2000,f.FINISH_DATE) AS DATE),
           RTRIM(v._Description), RTRIM(r._Description), d._Fld2339, d._Fld2340,
           COALESCE(NULLIF(RTRIM(d._Fld2296_S),N''),NULLIF(RTRIM(dep._Description),N'')), COALESCE(NULLIF(RTRIM(d._Fld2295_S),N''),NULLIF(RTRIM(arr._Description),N'')),
           RTRIM(d._Number), RTRIM(tp._Description), N'Привлеченное', RTRIM(c._Description), COALESCE(NULLIF(LTRIM(RTRIM(cu._Description)),N''),N'Не указан')
    FROM dbo._Document360 d
    LEFT JOIN D360_FINISH f ON d._IDRRef=f.DOCUMENT_ID
    LEFT JOIN dbo._Reference259 v ON d._Fld2352RRef=v._IDRRef
    LEFT JOIN dbo._Reference205 r ON d._Fld2321RRef=r._IDRRef
    LEFT JOIN dbo._Reference223 dep ON d._Fld2296_RRRef=dep._IDRRef
    LEFT JOIN dbo._Reference223 arr ON d._Fld2295_RRRef=arr._IDRRef
    LEFT JOIN dbo._Reference181 tp ON d._Fld2300RRef=tp._IDRRef
    LEFT JOIN dbo._Reference128 c ON d._Fld2330RRef=c._IDRRef
    LEFT JOIN dbo._Reference111 cu ON d._Fld2317_RRRef=cu._IDRRef
)
SELECT start_date,finish_date,truck,direction,mileage,mileage_empty,departure,arrival,number,type,truck_owner,carrier,customer
FROM DELIVERY;
