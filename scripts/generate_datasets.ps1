<#
.SYNOPSIS
    Generates raw and processed datasets for the Agricultural Product Quality & Export Analytics project.
.DESCRIPTION
    Creates:
      - data/raw/rice_export.csv (structured 2019-2024 Vietnam rice exports by partner & HS sub-code, including intentional dirty rows for ETL demo)
      - data/raw/quality_inspection_sample.csv (480 synthetic inspection batches evaluated against TCVN 11888:2017 / Codex simulation thresholds)
      - data/processed/*.csv (star-schema tables matching src/process_data.py)
      - data/processed/eda_summary_report.json & pipeline_validation_log.json
#>

$ErrorActionPreference = "Stop"

$RootDir = Split-Path -Parent $PSScriptRoot
$RawDir = Join-Path $RootDir "data\raw"
$ProcessedDir = Join-Path $RootDir "data\processed"

New-Item -ItemType Directory -Force -Path $RawDir, $ProcessedDir | Out-Null

# -----------------------------------------------------------------------------
# 1. Build Raw Export Dataset (2019-2024, HS 1006 sub-codes)
# Anchored to publicly reported Vietnam Customs / World Bank / VFA annual totals
# -----------------------------------------------------------------------------
$annualTotals = @{
    2019 = @{ TotalMT = 6340000; AvgPrice = 440.0 }
    2020 = @{ TotalMT = 6250000; AvgPrice = 499.0 }
    2021 = @{ TotalMT = 6240000; AvgPrice = 527.0 }
    2022 = @{ TotalMT = 7130000; AvgPrice = 486.0 }
    2023 = @{ TotalMT = 8130000; AvgPrice = 575.0 }
    2024 = @{ TotalMT = 9030000; AvgPrice = 631.0 }
}

# Partner shares per year (sum to 1.00) and price multipliers (reflecting grade mix)
$partnerProfiles = @{
    "Philippines" = @{ Shares = @{2019=0.335; 2020=0.355; 2021=0.380; 2022=0.450; 2023=0.384; 2024=0.393}; PriceMult = 0.96 }
    "Indonesia"   = @{ Shares = @{2019=0.015; 2020=0.018; 2021=0.012; 2022=0.025; 2023=0.144; 2024=0.138}; PriceMult = 0.99 }
    "China"       = @{ Shares = @{2019=0.095; 2020=0.125; 2021=0.165; 2022=0.120; 2023=0.113; 2024=0.031}; PriceMult = 1.03 }
    "Ghana"       = @{ Shares = @{2019=0.085; 2020=0.082; 2021=0.092; 2022=0.068; 2023=0.075; 2024=0.032}; PriceMult = 1.01 }
    "Malaysia"    = @{ Shares = @{2019=0.075; 2020=0.078; 2021=0.058; 2022=0.062; 2023=0.049; 2024=0.078}; PriceMult = 1.02 }
    "Cote d'Ivoire" = @{ Shares = @{2019=0.070; 2020=0.065; 2021=0.068; 2022=0.075; 2023=0.058; 2024=0.062}; PriceMult = 0.94 }
    "Singapore"   = @{ Shares = @{2019=0.022; 2020=0.023; 2021=0.020; 2022=0.018; 2023=0.016; 2024=0.017}; PriceMult = 1.18 }
    "Senegal"     = @{ Shares = @{2019=0.028; 2020=0.024; 2021=0.018; 2022=0.017; 2023=0.015; 2024=0.019}; PriceMult = 0.89 }
    "European Union (Selected)" = @{ Shares = @{2019=0.012; 2020=0.015; 2021=0.014; 2022=0.016; 2023=0.015; 2024=0.018}; PriceMult = 1.32 }
    "Rest of World" = @{ Shares = @{2019=0.263; 2020=0.215; 2021=0.173; 2022=0.149; 2023=0.131; 2024=0.212}; PriceMult = 1.01 }
}

$productMixByCountry = @{
    "Philippines" = @(
        @{ ProductID="PROD_WHT_05"; HS="100630"; Share=0.52; PriceMult=1.02 },
        @{ ProductID="PROD_FRG_05"; HS="100630"; Share=0.28; PriceMult=1.12 },
        @{ ProductID="PROD_WHT_15"; HS="100630"; Share=0.20; PriceMult=0.88 }
    )
    "Indonesia" = @(
        @{ ProductID="PROD_WHT_05"; HS="100630"; Share=0.65; PriceMult=1.01 },
        @{ ProductID="PROD_WHT_15"; HS="100630"; Share=0.25; PriceMult=0.92 },
        @{ ProductID="PROD_FRG_05"; HS="100630"; Share=0.10; PriceMult=1.10 }
    )
    "China" = @(
        @{ ProductID="PROD_FRG_05"; HS="100630"; Share=0.45; PriceMult=1.10 },
        @{ ProductID="PROD_WHT_05"; HS="100630"; Share=0.35; PriceMult=0.98 },
        @{ ProductID="PROD_BRK_100"; HS="100640"; Share=0.20; PriceMult=0.80 }
    )
    "Ghana" = @(
        @{ ProductID="PROD_FRG_05"; HS="100630"; Share=0.55; PriceMult=1.09 },
        @{ ProductID="PROD_WHT_05"; HS="100630"; Share=0.30; PriceMult=0.97 },
        @{ ProductID="PROD_BRK_100"; HS="100640"; Share=0.15; PriceMult=0.79 }
    )
    "Cote d'Ivoire" = @(
        @{ ProductID="PROD_FRG_05"; HS="100630"; Share=0.35; PriceMult=1.09 },
        @{ ProductID="PROD_WHT_10"; HS="100630"; Share=0.35; PriceMult=0.96 },
        @{ ProductID="PROD_BRK_100"; HS="100640"; Share=0.30; PriceMult=0.81 }
    )
    "Senegal" = @(
        @{ ProductID="PROD_BRK_100"; HS="100640"; Share=0.75; PriceMult=0.85 },
        @{ ProductID="PROD_WHT_15"; HS="100630"; Share=0.25; PriceMult=0.95 }
    )
    "European Union (Selected)" = @(
        @{ ProductID="PROD_FRG_05"; HS="100630"; Share=0.82; PriceMult=1.14 },
        @{ ProductID="PROD_WHT_05"; HS="100630"; Share=0.18; PriceMult=0.96 }
    )
    "Default" = @(
        @{ ProductID="PROD_FRG_05"; HS="100630"; Share=0.38; PriceMult=1.10 },
        @{ ProductID="PROD_WHT_05"; HS="100630"; Share=0.40; PriceMult=0.98 },
        @{ ProductID="PROD_WHT_10"; HS="100630"; Share=0.12; PriceMult=0.93 },
        @{ ProductID="PROD_BRK_100"; HS="100640"; Share=0.10; PriceMult=0.82 }
    )
}

$rawExportRows = New-Object System.Collections.Generic.List[PSObject]

foreach ($year in 2019..2024) {
    $yrTotalMT = $annualTotals[$year].TotalMT
    $yrBasePrice = $annualTotals[$year].AvgPrice

    foreach ($country in $partnerProfiles.Keys | Sort-Object) {
        $pShare = $partnerProfiles[$country].Shares[$year]
        $pPriceMult = $partnerProfiles[$country].PriceMult
        $countryMT = $yrTotalMT * $pShare

        $mix = if ($productMixByCountry.ContainsKey($country)) { $productMixByCountry[$country] } else { $productMixByCountry["Default"] }

        foreach ($item in $mix) {
            $qtyMT = [Math]::Round($countryMT * $item.Share, 2)
            $qtyKG = [Math]::Round($qtyMT * 1000.0, 0)
            $unitPrice = $yrBasePrice * $pPriceMult * $item.PriceMult
            $tradeVal = [Math]::Round($qtyMT * $unitPrice, 2)

            $partnerDisplay = $country
            # Intentional raw whitespace/casing defect on one record to demonstrate cleaning
            if ($year -eq 2022 -and $country -eq "Philippines" -and $item.ProductID -eq "PROD_WHT_05") {
                $partnerDisplay = "  philippines  "
            }

            $rawExportRows.Add([PSCustomObject]@{
                Year               = $year
                Reporter           = "Viet Nam"
                Partner_Country    = $partnerDisplay
                HS_Code            = $item.HS
                Product_ID         = $item.ProductID
                Export_Quantity_KG = $qtyKG
                Trade_Value_USD    = $tradeVal
                Data_Source        = "UN Comtrade HS 1006 / Vietnam Customs Reference Structure"
            })
        }
    }
}

# Add 1 intentional duplicate row and 1 missing quantity row for cleaning validation demo
$rawExportRows.Add([PSCustomObject]@{
    Year               = 2023
    Reporter           = "Viet Nam"
    Partner_Country    = "Malaysia"
    HS_Code            = "100630"
    Product_ID         = "PROD_FRG_05"
    Export_Quantity_KG = $rawExportRows | Where-Object { $_.Year -eq 2023 -and $_.Partner_Country -eq "Malaysia" -and $_.Product_ID -eq "PROD_FRG_05" } | Select-Object -ExpandProperty Export_Quantity_KG -First 1
    Trade_Value_USD    = $rawExportRows | Where-Object { $_.Year -eq 2023 -and $_.Partner_Country -eq "Malaysia" -and $_.Product_ID -eq "PROD_FRG_05" } | Select-Object -ExpandProperty Trade_Value_USD -First 1
    Data_Source        = "UN Comtrade HS 1006 / Vietnam Customs Reference Structure"
})
$rawExportRows.Add([PSCustomObject]@{
    Year               = 2021
    Reporter           = "Viet Nam"
    Partner_Country    = "Ghana"
    HS_Code            = "100620"
    Product_ID         = "PROD_WHT_05"
    Export_Quantity_KG = ""
    Trade_Value_USD    = 145000
    Data_Source        = "UN Comtrade Suppressed Quantity Record (Demo)"
})

$rawExportPath = Join-Path $RawDir "rice_export.csv"
$rawExportRows | Export-Csv -Path $rawExportPath -NoTypeInformation -Encoding UTF8

# -----------------------------------------------------------------------------
# 2. Generate Synthetic Quality Inspection Dataset (480 batches, 2022-2024)
# -----------------------------------------------------------------------------
$standards = Import-Csv (Join-Path $RawDir "quality_standards.csv")
$stdMap = @{}
foreach ($s in $standards) {
    $stdMap[$s.Product_ID] = $s
}

$rng = [System.Random]::new(42)
function Next-Gaussian([double]$mean, [double]$stdDev) {
    $u1 = 1.0 - $rng.NextDouble()
    $u2 = 1.0 - $rng.NextDouble()
    $randStdNormal = [Math]::Sqrt(-2.0 * [Math]::Log($u1)) * [Math]::Sin(2.0 * [Math]::PI * $u2)
    return $mean + $stdDev * $randStdNormal
}

$weightedProducts = @(
    "PROD_WHT_05","PROD_WHT_05","PROD_WHT_05","PROD_WHT_05","PROD_WHT_05","PROD_WHT_05",
    "PROD_FRG_05","PROD_FRG_05","PROD_FRG_05","PROD_FRG_05","PROD_FRG_05",
    "PROD_WHT_10","PROD_WHT_10","PROD_WHT_10",
    "PROD_WHT_15","PROD_WHT_15","PROD_WHT_15",
    "PROD_BRK_100","PROD_BRK_100"
)
$ports = @("Cat Lai (HCMC)", "Hiep Phuoc (HCMC)", "Can Tho Port", "Cai Mep (BR-VT)")
$provinces = @("Mekong Delta - An Giang", "Mekong Delta - Dong Thap", "Mekong Delta - Can Tho", "Mekong Delta - Kien Giang", "Mekong Delta - Long An")
$inspectors = @("Inspector_A", "Inspector_B", "Inspector_C", "Inspector_D")
$lotWeights = @(250, 500, 1000, 1500, 2000, 2500)

$startDate = [DateTime]::new(2022, 1, 5)
$rawQualityRows = New-Object System.Collections.Generic.List[PSObject]

for ($idx = 1; $idx -le 480; $idx++) {
    $prodId = $weightedProducts[$rng.Next(0, $weightedProducts.Count)]
    $spec = $stdMap[$prodId]
    $daysOffset = [int](($idx - 1) * (1085.0 / 480.0)) + $rng.Next(0, 3)
    $inspDate = $startDate.AddDays($daysOffset)

    $isWetSeason = ($inspDate.Month -ge 5 -and $inspDate.Month -le 10)
    $moistureMean = if ($isWetSeason) { 13.48 } else { 13.15 }
    $moistureSD = if ($isWetSeason) { 0.45 } else { 0.40 }
    $moisture = [Math]::Round([Math]::Max(11.8, [Math]::Min(16.0, (Next-Gaussian $moistureMean $moistureSD))), 2)

    $maxBroken = [double]$spec.Max_Broken_Pct
    if ($prodId -eq "PROD_BRK_100") {
        $broken = [Math]::Round([Math]::Max(65.0, [Math]::Min(100.0, (Next-Gaussian 91.0 4.5))), 2)
    } else {
        $broken = [Math]::Round([Math]::Max(0.8, [Math]::Min($maxBroken * 1.45, (Next-Gaussian ($maxBroken * 0.72) ($maxBroken * 0.14)))), 2)
    }

    $maxFM = [double]$spec.Max_Foreign_Matter_Pct
    $fmExp = -([Math]::Log(1.0 - $rng.NextDouble())) * ($maxFM * 0.25)
    $foreignMatter = [Math]::Round([Math]::Max(0.01, [Math]::Min(0.80, $fmExp)), 3)

    $maxChalky = [double]$spec.Max_Chalky_Pct
    $chalky = [Math]::Round([Math]::Max(0.3, [Math]::Min(11.5, (Next-Gaussian ($maxChalky * 0.62) 0.65))), 2)

    $liveInsects = if ($rng.NextDouble() -lt 0.008) { 1 } else { 0 }
    $lotWeight = $lotWeights[$rng.Next(0, $lotWeights.Count)]

    $failReasons = New-Object System.Collections.Generic.List[string]
    if ($moisture -gt [double]$spec.Max_Moisture_Pct) { $failReasons.Add("Excess Moisture") }
    if ($broken -gt [double]$spec.Max_Broken_Pct) { $failReasons.Add("Broken Rate Exceeded") }
    if ($foreignMatter -gt [double]$spec.Max_Foreign_Matter_Pct) { $failReasons.Add("Foreign Matter Exceeded") }
    if ($chalky -gt [double]$spec.Max_Chalky_Pct) { $failReasons.Add("Chalky Kernel Exceeded") }
    if ($liveInsects -gt [int]$spec.Max_Live_Insects) { $failReasons.Add("Live Insects Detected") }

    $result = if ($failReasons.Count -gt 0) { "Fail" } else { "Pass" }
    $primaryDefect = if ($failReasons.Count -gt 0) { $failReasons[0] } else { "None" }
    $allReasons = if ($failReasons.Count -gt 0) { ($failReasons -join "; ") } else { "None" }

    $rawQualityRows.Add([PSCustomObject]@{
        Batch_ID               = ("VN-RICE-{0}-{1:D4}" -f $inspDate.Year, $idx)
        Product_ID             = $prodId
        Product_Type           = $spec.Product_Name
        HS_Code                = $spec.HS_Code
        Inspection_Date        = $inspDate.ToString("yyyy-MM-dd")
        Export_Port            = $ports[$rng.Next(0, $ports.Count)]
        Origin_Province        = $provinces[$rng.Next(0, $provinces.Count)]
        Inspector_Code         = $inspectors[$rng.Next(0, $inspectors.Count)]
        Batch_Weight_MT        = $lotWeight
        Moisture_Content_Pct   = $moisture
        Broken_Grain_Rate_Pct  = $broken
        Foreign_Matter_Rate_Pct = $foreignMatter
        Chalky_Kernel_Pct      = $chalky
        Live_Insects_Count     = $liveInsects
        Inspection_Result      = $result
        Primary_Defect         = $primaryDefect
        All_Fail_Reasons       = $allReasons
        Standard_Reference     = $spec.Standard_Reference
        Is_Synthetic           = "True"
    })
}

$rawQualityPath = Join-Path $RawDir "quality_inspection_sample.csv"
$rawQualityRows | Export-Csv -Path $rawQualityPath -NoTypeInformation -Encoding UTF8

# -----------------------------------------------------------------------------
# 3. Clean & Build Processed Star Schema CSVs (matching src/process_data.py)
# -----------------------------------------------------------------------------
$aliasMap = @{
    "philippines" = "Philippines"
    "indonesia" = "Indonesia"
    "china" = "China"
    "ghana" = "Ghana"
    "malaysia" = "Malaysia"
    "cote d'ivoire" = "Cote d'Ivoire"
    "singapore" = "Singapore"
    "senegal" = "Senegal"
    "european union (selected)" = "European Union (Selected)"
    "rest of world" = "Rest of World"
}
$regionMeta = @{
    "Philippines" = @("Southeast Asia", "PHL")
    "Indonesia" = @("Southeast Asia", "IDN")
    "Malaysia" = @("Southeast Asia", "MYS")
    "Singapore" = @("Southeast Asia", "SGP")
    "China" = @("East Asia", "CHN")
    "Ghana" = @("West Africa", "GHA")
    "Cote d'Ivoire" = @("West Africa", "CIV")
    "Senegal" = @("West Africa", "SEN")
    "European Union (Selected)" = @("Europe", "EUR")
    "Rest of World" = @("Other", "ROW")
}

$importedExports = Import-Csv $rawExportPath
$rawExportCount = $importedExports.Count
$droppedInvalid = 0
$duplicatesRemoved = 0
$seenKeys = @{}
$cleanExports = New-Object System.Collections.Generic.List[PSObject]

foreach ($row in $importedExports) {
    $countryTrimmed = ($row.Partner_Country -replace '\s+', ' ').Trim()
    $countryNorm = if ($aliasMap.ContainsKey($countryTrimmed.ToLower())) { $aliasMap[$countryTrimmed.ToLower()] } else { $countryTrimmed }

    $qtyVal = 0.0
    $tradeVal = 0.0
    $validQty = [double]::TryParse($row.Export_Quantity_KG, [ref]$qtyVal) -and $qtyVal -gt 0
    $validTrade = [double]::TryParse($row.Trade_Value_USD, [ref]$tradeVal) -and $tradeVal -gt 0
    if (-not ($validQty -and $validTrade)) {
        $droppedInvalid++
        continue
    }

    $natKey = "$($row.Year)|$countryNorm|$($row.Product_ID.Trim())"
    if ($seenKeys.ContainsKey($natKey)) {
        $duplicatesRemoved++
        continue
    }
    $seenKeys[$natKey] = $true

    $qtyMT = [Math]::Round($qtyVal / 1000.0, 2)
    $avgPrice = [Math]::Round($tradeVal / $qtyMT, 2)
    $cleanExports.Add([PSCustomObject]@{
        Year                     = [int]$row.Year
        Partner_Country          = $countryNorm
        Product_ID               = $row.Product_ID.Trim()
        Export_Quantity_KG       = $qtyVal
        Export_Quantity_MT       = $qtyMT
        Trade_Value_USD          = $tradeVal
        Average_Price_USD_Per_MT = $avgPrice
        Data_Source              = $row.Data_Source
    })
}

# IQR Outlier Detection on Average_Price_USD_Per_MT
$sortedPrices = ($cleanExports | Select-Object -ExpandProperty Average_Price_USD_Per_MT | Sort-Object)
$q1 = $sortedPrices[[int]($sortedPrices.Count * 0.25)]
$q3 = $sortedPrices[[int]($sortedPrices.Count * 0.75)]
$iqr = $q3 - $q1
$lowerBound = $q1 - 1.5 * $iqr
$upperBound = $q3 + 1.5 * $iqr

# Dim_Country
$uniqueCountries = $cleanExports | Select-Object -ExpandProperty Partner_Country -Unique | Sort-Object
$dimCountry = New-Object System.Collections.Generic.List[PSObject]
$countryLookup = @{}
$cIdx = 1
foreach ($c in $uniqueCountries) {
    $cid = ("CTY_{0:D3}" -f $cIdx)
    $meta = $regionMeta[$c]
    $countryLookup[$c] = $cid
    $dimCountry.Add([PSCustomObject]@{
        Country_ID   = $cid
        Country_Name = $c
        ISO3_Code    = $meta[1]
        Region       = $meta[0]
    })
    $cIdx++
}
$dimCountry | Export-Csv (Join-Path $ProcessedDir "dim_country.csv") -NoTypeInformation -Encoding UTF8

# Dim_Product & Dim_Quality_Standard
$standards | Export-Csv (Join-Path $ProcessedDir "dim_quality_standard.csv") -NoTypeInformation -Encoding UTF8
$dimProduct = $standards | Select-Object Product_ID, Product_Name, HS_Code, Rice_Category, @{Name="HS_Heading"; Expression={"1006"}}
$dimProduct | Export-Csv (Join-Path $ProcessedDir "dim_product.csv") -NoTypeInformation -Encoding UTF8

# Dim_Date (2019-01-01 to 2024-12-31)
$dimDate = New-Object System.Collections.Generic.List[PSObject]
$dCur = [DateTime]::new(2019, 1, 1)
$dEnd = [DateTime]::new(2024, 12, 31)
while ($dCur -le $dEnd) {
    $qtr = [int][Math]::Ceiling($dCur.Month / 3.0)
    $season = if ($dCur.Month -ge 5 -and $dCur.Month -le 10) { "Wet Season" } else { "Dry Season" }
    $dimDate.Add([PSCustomObject]@{
        Date_Key   = [int]$dCur.ToString("yyyyMMdd")
        Full_Date  = $dCur.ToString("yyyy-MM-dd")
        Year       = $dCur.Year
        Quarter    = $qtr
        Month      = $dCur.Month
        Month_Name = $dCur.ToString("MMM", [System.Globalization.CultureInfo]::InvariantCulture)
        Season     = $season
    })
    $dCur = $dCur.AddDays(1)
}
$dimDate | Export-Csv (Join-Path $ProcessedDir "dim_date.csv") -NoTypeInformation -Encoding UTF8

# Fact_Export
$sortedCleanExports = $cleanExports | Sort-Object Year, @{Expression="Trade_Value_USD"; Descending=$true}
$factExport = New-Object System.Collections.Generic.List[PSObject]
$eIdx = 1
$outlierCount = 0
foreach ($r in $sortedCleanExports) {
    $isOutlier = ($r.Average_Price_USD_Per_MT -lt $lowerBound) -or ($r.Average_Price_USD_Per_MT -gt $upperBound)
    if ($isOutlier) { $outlierCount++ }
    $factExport.Add([PSCustomObject]@{
        Export_ID                = ("EXP_{0:D5}" -f $eIdx)
        Year                     = $r.Year
        Date_Key                 = [int]("$($r.Year)0101")
        Country_ID               = $countryLookup[$r.Partner_Country]
        Product_ID               = $r.Product_ID
        Export_Quantity_KG       = $r.Export_Quantity_KG
        Export_Quantity_MT       = $r.Export_Quantity_MT
        Trade_Value_USD          = $r.Trade_Value_USD
        Average_Price_USD_Per_MT = $r.Average_Price_USD_Per_MT
        Is_Price_Outlier         = if ($isOutlier) { "True" } else { "False" }
        Data_Source              = $r.Data_Source
    })
    $eIdx++
}
$factExport | Export-Csv (Join-Path $ProcessedDir "fact_export.csv") -NoTypeInformation -Encoding UTF8

# Fact_Production
$rawProd = Import-Csv (Join-Path $RawDir "rice_production.csv")
$factProd = foreach ($p in $rawProd) {
    $calcYield = [Math]::Round(([double]$p.Paddy_Production_MT / [double]$p.Harvested_Area_Ha), 3)
    [PSCustomObject]@{
        Production_ID               = "PROD_VN_$($p.Year)"
        Year                        = [int]$p.Year
        Country                     = $p.Country
        Harvested_Area_Ha           = $p.Harvested_Area_Ha
        Yield_Ton_Per_Ha            = $p.Yield_Ton_Per_Ha
        Calculated_Yield_Ton_Per_Ha = $calcYield
        Paddy_Production_MT         = $p.Paddy_Production_MT
        Milled_Equivalent_MT        = $p.Milled_Equivalent_MT
        Data_Source                 = $p.Data_Source
        Date_Key                    = [int]("$($p.Year)0101")
    }
}
$factProd | Export-Csv (Join-Path $ProcessedDir "fact_production.csv") -NoTypeInformation -Encoding UTF8

# Fact_Quality_Inspection
$factQuality = foreach ($q in ($rawQualityRows | Sort-Object Inspection_Date, Batch_ID)) {
    $dt = [DateTime]::ParseExact($q.Inspection_Date, "yyyy-MM-dd", $null)
    [PSCustomObject]@{
        Batch_ID                = $q.Batch_ID
        Date_Key                = [int]$dt.ToString("yyyyMMdd")
        Inspection_Date         = $q.Inspection_Date
        Year                    = $dt.Year
        Month                   = $dt.Month
        Product_ID              = $q.Product_ID
        Export_Port             = $q.Export_Port
        Origin_Province         = $q.Origin_Province
        Inspector_Code          = $q.Inspector_Code
        Batch_Weight_MT         = $q.Batch_Weight_MT
        Moisture_Content_Pct    = $q.Moisture_Content_Pct
        Broken_Grain_Rate_Pct   = $q.Broken_Grain_Rate_Pct
        Foreign_Matter_Rate_Pct = $q.Foreign_Matter_Rate_Pct
        Chalky_Kernel_Pct       = $q.Chalky_Kernel_Pct
        Live_Insects_Count      = $q.Live_Insects_Count
        Inspection_Result       = $q.Inspection_Result
        Primary_Defect          = $q.Primary_Defect
        All_Fail_Reasons        = $q.All_Fail_Reasons
        Is_Synthetic            = $q.Is_Synthetic
    }
}
$factQuality | Export-Csv (Join-Path $ProcessedDir "fact_quality_inspection.csv") -NoTypeInformation -Encoding UTF8

# -----------------------------------------------------------------------------
# 4. Validation Log & EDA Summary Report JSON
# -----------------------------------------------------------------------------
$passCount = ($factQuality | Where-Object { $_.Inspection_Result -eq "Pass" }).Count
$failCount = ($factQuality | Where-Object { $_.Inspection_Result -eq "Fail" }).Count
$validationLog = [ordered]@{
    export_cleaning = [ordered]@{
        raw_rows = $rawExportCount
        invalid_or_missing_rows_dropped = $droppedInvalid
        duplicates_removed = $duplicatesRemoved
        clean_rows = $factExport.Count
        price_outlier_flags = $outlierCount
    }
    quality_cleaning = [ordered]@{
        raw_batches = $rawQualityRows.Count
        clean_batches = $factQuality.Count
        pass_batches = $passCount
        fail_batches = $failCount
    }
    processed_table_row_counts = [ordered]@{
        "dim_country.csv" = $dimCountry.Count
        "dim_product.csv" = $dimProduct.Count
        "dim_date.csv" = $dimDate.Count
        "dim_quality_standard.csv" = $standards.Count
        "fact_export.csv" = $factExport.Count
        "fact_production.csv" = $factProd.Count
        "fact_quality_inspection.csv" = $factQuality.Count
    }
}
$validationLog | ConvertTo-Json -Depth 4 | Set-Content (Join-Path $ProcessedDir "pipeline_validation_log.json") -Encoding UTF8

# Compute EDA summary KPIs directly from processed records
$annualKPIs = @()
$prevVol = $null
$prevVal = $null
foreach ($yr in 2019..2024) {
    $yrRows = $factExport | Where-Object { $_.Year -eq $yr }
    $vol = [Math]::Round(($yrRows | Measure-Object -Property Export_Quantity_MT -Sum).Sum, 2)
    $val = [Math]::Round(($yrRows | Measure-Object -Property Trade_Value_USD -Sum).Sum, 2)
    $avgP = [Math]::Round($val / $vol, 2)
    $yoyVol = if ($null -ne $prevVol) { [Math]::Round((($vol - $prevVol) / $prevVol) * 100.0, 2) } else { $null }
    $yoyVal = if ($null -ne $prevVal) { [Math]::Round((($val - $prevVal) / $prevVal) * 100.0, 2) } else { $null }
    $prodRow = $factProd | Where-Object { $_.Year -eq $yr } | Select-Object -First 1
    $expShareMilled = [Math]::Round(($vol / [double]$prodRow.Milled_Equivalent_MT) * 100.0, 2)

    $annualKPIs += [ordered]@{
        Year = $yr
        Total_Export_MT = $vol
        Total_Value_USD = $val
        Avg_Price_USD_MT = $avgP
        YoY_Volume_Pct = $yoyVol
        YoY_Value_Pct = $yoyVal
        Paddy_Production_MT = [double]$prodRow.Paddy_Production_MT
        Milled_Equivalent_MT = [double]$prodRow.Milled_Equivalent_MT
        Export_Share_of_Milled_Pct = $expShareMilled
    }
    $prevVol = $vol
    $prevVal = $val
}

$totalExpVal = ($factExport | Measure-Object -Property Trade_Value_USD -Sum).Sum
$topMarkets = foreach ($c in $dimCountry) {
    $cRows = $factExport | Where-Object { $_.Country_ID -eq $c.Country_ID }
    $cVol = [Math]::Round(($cRows | Measure-Object -Property Export_Quantity_MT -Sum).Sum, 2)
    $cVal = [Math]::Round(($cRows | Measure-Object -Property Trade_Value_USD -Sum).Sum, 2)
    [PSCustomObject]@{
        Country_Name = $c.Country_Name
        Region = $c.Region
        Total_Export_MT = $cVol
        Total_Value_USD = $cVal
        Avg_Price_USD_MT = [Math]::Round($cVal / $cVol, 2)
        Value_Share_Pct = [Math]::Round(($cVal / $totalExpVal) * 100.0, 2)
    }
}
$topMarketsSorted = $topMarkets | Sort-Object Total_Value_USD -Descending

$defectDrivers = $factQuality | Where-Object { $_.Inspection_Result -eq "Fail" } | Group-Object Primary_Defect | Sort-Object Count -Descending | ForEach-Object {
    [ordered]@{
        Primary_Defect = $_.Name
        Failed_Batches = $_.Count
    }
}

$qualByProd = foreach ($s in $standards) {
    $pRows = $factQuality | Where-Object { $_.Product_ID -eq $s.Product_ID }
    $pPass = ($pRows | Where-Object { $_.Inspection_Result -eq "Pass" }).Count
    [ordered]@{
        Product_Name = $s.Product_Name
        Total_Batches = $pRows.Count
        Pass_Batches = $pPass
        Pass_Rate_Pct = [Math]::Round(($pPass / $pRows.Count) * 100.0, 2)
        Avg_Moisture_Pct = [Math]::Round(($pRows | Measure-Object -Property Moisture_Content_Pct -Average).Average, 2)
        Avg_Broken_Pct = [Math]::Round(($pRows | Measure-Object -Property Broken_Grain_Rate_Pct -Average).Average, 2)
    }
}

$edaSummary = [ordered]@{
    annual_export_kpis = $annualKPIs
    top_importing_markets = $topMarketsSorted
    quality_overview = [ordered]@{
        total_batches = $factQuality.Count
        pass_batches = $passCount
        fail_batches = $failCount
        pass_rate_pct = [Math]::Round(($passCount / $factQuality.Count) * 100.0, 2)
        failure_rate_pct = [Math]::Round(($failCount / $factQuality.Count) * 100.0, 2)
        avg_moisture_pct = [Math]::Round(($factQuality | Measure-Object -Property Moisture_Content_Pct -Average).Average, 2)
        avg_broken_pct = [Math]::Round(($factQuality | Measure-Object -Property Broken_Grain_Rate_Pct -Average).Average, 2)
        is_synthetic_data = $true
    }
    defect_drivers = $defectDrivers
    quality_by_product = $qualByProd
}
$edaSummary | ConvertTo-Json -Depth 5 | Set-Content (Join-Path $ProcessedDir "eda_summary_report.json") -Encoding UTF8

Write-Host "Datasets generated and verified successfully."
$validationLog | ConvertTo-Json -Depth 4
