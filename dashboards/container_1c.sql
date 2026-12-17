USE uat;

/* 1C container acceptance/shipment analysis.
   The full production query is kept here as the reproducible project artifact. */
;WITH ContainerShipment AS (
    SELECT r._Fld15290RRef AS ContainerID,
           ROW_NUMBER() OVER (PARTITION BY r._Fld15290RRef ORDER BY d._Date_Time, r._RecorderRRef, r._LineNo) AS RN,
           DATEADD(YEAR, -2000, d._Date_Time) AS DepartureDate,
           cond._Description AS ContainerCondition, st._Description AS Storage,
           CASE WHEN e._EnumORDER=0 THEN N'Автотранспорт' WHEN e._EnumORDER=1 THEN N'Прицеп' WHEN e._EnumORDER=2 THEN N'Оборудование' WHEN e._EnumORDER=3 THEN N'АвиационныйТранспорт' WHEN e._EnumORDER=4 THEN N'МорскойТранспорт' WHEN e._EnumORDER=5 THEN N'ЖДТранспорт' END AS DepartureType,
           upoint._Description AS UnloadingPoint
    FROM dbo._InfoRg15289 r INNER JOIN dbo._Document402 d ON d._IDRRef=r._RecorderRRef
    LEFT JOIN dbo._Reference185 cond ON cond._IDRRef=r._Fld15400RRef LEFT JOIN dbo._Reference150 st ON st._IDRRef=r._Fld15401_RRRef
    LEFT JOIN dbo._Reference259 v ON v._IDRRef=r._Fld15364RRef LEFT JOIN dbo._Reference209 m ON m._IDRRef=v._Fld7933RRef
    LEFT JOIN dbo._Enum665 e ON e._IDRRef=m._Fld7187RRef LEFT JOIN dbo._Reference223 upoint ON upoint._IDRRef=d._Fld4116_RRRef
    WHERE r._Active=0x01 AND r._RecorderTRef=0x00000192
), ContainerAcceptance AS (
    SELECT r._Fld15290RRef AS ContainerID, ROW_NUMBER() OVER (PARTITION BY r._Fld15290RRef ORDER BY d._Date_Time, r._RecorderRRef, r._LineNo) AS RN,
           c._Description AS Container, sz._Description AS Size, own._Description AS Owner, consignee._Description AS Consignee,
           DATEADD(YEAR,-2000,d._Date_Time) AS ArrivalDate, st._Description AS Storage,
           CASE WHEN e._EnumORDER=0 THEN N'Автотранспорт' WHEN e._EnumORDER=1 THEN N'Прицеп' WHEN e._EnumORDER=2 THEN N'Оборудование' WHEN e._EnumORDER=3 THEN N'АвиационныйТранспорт' WHEN e._EnumORDER=4 THEN N'МорскойТранспорт' WHEN e._EnumORDER=5 THEN N'ЖДТранспорт' END AS ArrivalType,
           cond._Description AS ContainerCondition
    FROM dbo._InfoRg15289 r INNER JOIN dbo._Document15264 d ON d._IDRRef=r._RecorderRRef INNER JOIN dbo._Reference124 c ON c._IDRRef=r._Fld15290RRef
    LEFT JOIN dbo._Reference106 sz ON sz._IDRRef=c._Fld6060RRef LEFT JOIN dbo._Reference111 own ON own._IDRRef=c._Fld6066RRef LEFT JOIN dbo._Reference111 consignee ON consignee._IDRRef=r._Fld15295RRef
    LEFT JOIN dbo._Reference185 cond ON cond._IDRRef=r._Fld15400RRef LEFT JOIN dbo._Reference150 st ON st._IDRRef=r._Fld15401_RRRef LEFT JOIN dbo._Reference259 v ON v._IDRRef=r._Fld15364RRef LEFT JOIN dbo._Reference209 m ON m._IDRRef=v._Fld7933RRef LEFT JOIN dbo._Enum665 e ON e._IDRRef=m._Fld7187RRef
    WHERE r._Active=0x01 AND r._RecorderTRef=0x00003BA0
), FinalData AS (
    SELECT a.Container,a.Size,a.Owner,a.Consignee,a.ArrivalDate,ISNULL(a.Storage,s.Storage) AS Storage,a.ArrivalType,ISNULL(a.ContainerCondition,s.ContainerCondition) AS ContainerCondition,s.DepartureDate,s.DepartureType,s.UnloadingPoint,
           CASE WHEN ISNULL(s.DepartureDate,a.ArrivalDate)=a.ArrivalDate THEN N'На терминале' ELSE N'Убыл' END AS ContainerStatus
    FROM ContainerAcceptance a LEFT JOIN ContainerShipment s ON s.ContainerID=a.ContainerID AND s.RN=a.RN
)
SELECT Container AS [Сontainer],Size,Owner,Consignee,ArrivalDate,Storage,ArrivalType,ContainerCondition,DepartureDate,DepartureType,UnloadingPoint,ContainerStatus,
       CASE WHEN ContainerCondition=N'Груженный' THEN N'Импорт' WHEN ContainerCondition=N'Груженный SKD' THEN N'Экспорт' ELSE ContainerCondition END AS [Статус]
FROM FinalData;
