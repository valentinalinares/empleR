# Consultar indicadores precalculados (EPEN/ENAHO)

Por defecto devuelve las series anuales nacionales. Para consultar los
trimestres móviles de Lima Metropolitana, usa `variante = "lima_movil"`.
Incluye tasas de desempleo, actividad y empleo. Las tasas de actividad y
empleo usan como denominador la población en edad de trabajar (PET); la
de desempleo usa la población económicamente activa (PEA), formada por
ocupados y desocupados.

## Usage

``` r
resumen_nacional(fuente = "todas", year = NULL, variante = NULL)
```

## Arguments

- fuente:

  `"EPEN"`, `"ENAHO"` o `"todas"` (por defecto).

- year:

  Filtrar por año. `NULL` devuelve todos los años.

- variante:

  Con `NULL` devuelve las series nacionales de EPEN
  (`"departamentos_anual"`) y ENAHO (`"anual"`) según la fuente elegida.
  Usa `"lima_movil"` para Lima Metropolitana (EPEN).

## Value

Un `data.frame` con columnas: `source`, `survey_variant`, `ambito`,
`year`, `period_label`, `activity_rate_pet`, `employment_rate_pet`,
`unemployment_rate_pea`, `income_monthly_weighted_mean`,
`hours_week_weighted_mean`, y más.

## Examples

``` r
# Comparar las consultas por ámbito
resumen_nacional("EPEN", year = 2024, variante = "lima_movil")
#> # A tibble: 12 × 19
#>    source survey_variant  year period_label        pet_population pea_population
#>    <chr>  <chr>          <dbl> <chr>                        <dbl>          <dbl>
#>  1 EPEN   lima_movil      2024 Trimestre Móvil -(…       8795152.       5849375.
#>  2 EPEN   lima_movil      2024 Trimestre Móvil -(…       8910094.       5840695.
#>  3 EPEN   lima_movil      2024 Trimestre Móvil -(…       8680838.       5741752.
#>  4 EPEN   lima_movil      2024 Trimestre Móvil -(…       8709338        5807207.
#>  5 EPEN   lima_movil      2024 Trimestre Móvil -(…       8737838.       5850951.
#>  6 EPEN   lima_movil      2024 Trimestre Móvil -(…       8881280        5806253.
#>  7 EPEN   lima_movil      2024 Trimestre Móvil -(…       8852466.       5820991.
#>  8 EPEN   lima_movil      2024 Trimestre Móvil -(…       8766339.       5822778.
#>  9 EPEN   lima_movil      2024 Trimestre Móvil -(…       8823653.       5823344.
#> 10 EPEN   lima_movil      2024 Trimestre Móvil -(…       8652337.       5705128.
#> 11 EPEN   lima_movil      2024 Trimestre Móvil -(…       8967408.       5879231.
#> 12 EPEN   lima_movil      2024 Trimestre Móvil -(…       8938907.       5898557.
#> # ℹ 13 more variables: occupied_population <dbl>,
#> #   unemployed_open_population <dbl>, hidden_unemployment_population <dbl>,
#> #   inactive_population <dbl>, activity_rate_pet <dbl>,
#> #   employment_rate_pet <dbl>, unemployment_rate_pea <dbl>,
#> #   income_monthly_weighted_mean <dbl>, hours_week_weighted_mean <dbl>,
#> #   women_share_weighted <dbl>, rural_share_weighted <dbl>,
#> #   occupation_count <dbl>, ambito <chr>
resumen_nacional(fuente = "EPEN")
#> # A tibble: 4 × 19
#>   source survey_variant       year period_label    pet_population pea_population
#>   <chr>  <chr>               <dbl> <chr>                    <dbl>          <dbl>
#> 1 EPEN   departamentos_anual  2022 Anual - (Ene-D…      25481684.      18184319.
#> 2 EPEN   departamentos_anual  2023 Anual - (Ene-D…      25910035.      18157195.
#> 3 EPEN   departamentos_anual  2024 Anual - (Ene-D…      26276644.      18344229.
#> 4 EPEN   departamentos_anual  2025 Anual - (Ene-D…      26601316.      18477203.
#> # ℹ 13 more variables: occupied_population <dbl>,
#> #   unemployed_open_population <dbl>, hidden_unemployment_population <dbl>,
#> #   inactive_population <dbl>, activity_rate_pet <dbl>,
#> #   employment_rate_pet <dbl>, unemployment_rate_pea <dbl>,
#> #   income_monthly_weighted_mean <dbl>, hours_week_weighted_mean <dbl>,
#> #   women_share_weighted <dbl>, rural_share_weighted <dbl>,
#> #   occupation_count <dbl>, ambito <chr>

# Tasa de desempleo EPEN departamentos por año
resumen_nacional("EPEN", variante = "departamentos_anual") |>
  subset(select = c(year, unemployment_rate_pea, activity_rate_pet))
#> # A tibble: 4 × 3
#>    year unemployment_rate_pea activity_rate_pet
#>   <dbl>                 <dbl>             <dbl>
#> 1  2022                0.0466             0.714
#> 2  2023                0.0538             0.701
#> 3  2024                0.0557             0.698
#> 4  2025                0.0488             0.695
```
