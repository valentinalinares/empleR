#' Calcular ingresos y horas de trabajo ponderados
#'
#' Calcula el ingreso promedio o mediano y las horas semanales promedio de
#' la población ocupada usando factores de expansión. El error estándar se
#' solicita con `incluir_inferencia = TRUE` y sigue siendo experimental. Si la
#' base contiene `OCUP300` o `labor_status_code`, conserva de forma explícita
#' el código de ocupado. Si no contiene una variable de condición de actividad,
#' supone que las filas recibidas ya corresponden a personas ocupadas.
#'
#' Para consultar tasas de desempleo, actividad y empleo, usa
#' [resumen_nacional()], que devuelve resultados ya calculados en el proyecto
#' con las bases completas del INEI.
#'
#' @param data `data.frame` con microdatos de EPEN (resultado de [descargar()]).
#' @param indicador Nombre del indicador a calcular:
#'   - `"ingreso_promedio"`: ingreso mensual medio proveniente del trabajo,
#'     sumando ocupaciones principal y secundaria e ingresos extraordinarios.
#'   - `"horas_promedio"`: total medio de horas trabajadas en la semana en
#'     todas las ocupaciones.
#'   - `"ingreso_mediano"`: mediana del mismo ingreso mensual.
#' @param por Variable(s) de agrupación: `"sex"`, `"region_code"`,
#'   `"education_code"`, `"institutional_sector_code"`, etc. Con `NULL` resume la base recibida.
#'   Una clave ausente forma un grupo con etiqueta `NA`. Si un grupo no tiene
#'   casos válidos, se conservan sus conteos y su estimación queda en `NA`.
#' @param var_strata Nombre de la variable de estrato. Detecta automáticamente
#'   `strata_code` (datos procesados) o `ESTRATO` (datos crudos INEI).
#' @param var_psu Nombre de la unidad primaria de muestreo (UPM). Detecta automáticamente
#'   `cluster_id` (datos procesados) o `CONGLOMERADO`/`CONGLOME` (datos crudos
#'   INEI). La detección automática exige que la muestra (`sample_id` o
#'   `MUESTRA`) y la región (`region_code`, `CCDD` o `REGION`) estén completas. Se combinan las
#'   tres columnas porque los números de conglomerado se repiten entre departamentos y
#'   muestras. Si ya tienes una clave completa, indícala en `var_psu`.
#' @param var_peso Nombre del factor de expansión. Si existe un solo candidato,
#'   lo detecta automáticamente. Si encuentra más de uno (por ejemplo,
#'   `FAC_T300` y `FAC300_ANUAL`), exige elegirlo de forma explícita.
#' @param var_estado Nombre de la variable de condición de actividad. Detecta
#'   `labor_status_code` o `OCUP300`. `NULL` permite la detección automática.
#' @param codigo_ocupado Código que identifica a las personas ocupadas en
#'   `var_estado`. En la EPEN es `"1"`.
#' @param var_indicador Nombre de la variable numérica que se desea resumir.
#'   Normalmente no hace falta indicarla: para ingreso se usan
#'   `labor_income_work_weighted` o `ingtrabw`, y para horas
#'   `hours_week_total` o `whoraT`. Sirve para solicitar expresamente otro
#'   concepto, como el ingreso o las horas de la ocupación principal.
#' @param incluir_inferencia Lógico. Si es `FALSE` (por defecto), devuelve solo
#'   la estimación puntual y la auditoría. Si es `TRUE`, agrega `error_std`
#'   usando la aproximación de diseño documentada abajo. La inferencia requiere
#'   identificadores completos de UPM y, cuando se usa, de estrato.
#'
#' @return Un `data.frame` con el indicador calculado y columnas de auditoría:
#'   `n_universo`, `n_estimacion`,
#'   `n_sin_peso`, `n_peso_invalido`, `n_sin_indicador`,
#'   `n_indicador_invalido`, `n_fuera_definicion` y
#'   `poblacion_representada`. Si `incluir_inferencia = TRUE`, agrega
#'   `error_std`. Los conteos de problemas no son mutuamente excluyentes.
#'
#' @section Definiciones y tratamiento de faltantes:
#' Los indicadores de ingreso excluyen valores iguales o menores que cero.
#' Esta regla reproduce el ingreso medio oficial de la EPEN, que resume las
#' remuneraciones positivas de trabajadores dependientes e independientes. Las
#' horas incluyen ceros válidos. En todos los indicadores se excluyen del
#' cálculo los pesos ausentes, no numéricos, no finitos o no positivos, y los
#' valores del indicador ausentes, no numéricos o no finitos. La salida informa
#' cuántos casos se excluyeron por cada motivo.
#'
#' La mediana usa la regla matemática de [survey::svyquantile()]: el extremo
#' inferior del intervalo donde la función de distribución ponderada alcanza
#' 0.5 (`qrule = "math"`).
#'
#' @section Inferencia experimental:
#' Las fichas EPEN describen un diseño probabilístico, estratificado, de áreas
#' y bietápico, independiente en cada departamento. La UPM implementada combina
#' muestra, región y conglomerado porque los números de conglomerado se
#' reutilizan entre departamentos. En la base anual departamental validada se
#' usa `ESTRATO` (`strata_code`). En la variante trimestral móvil de Lima
#' validada no se usa un estrato explícito: se debe indicar `var_strata = NA`.
#'
#' El coeficiente de variación (CV) relaciona el error estándar con la
#' estimación; el efecto de diseño (DEFF) compara la varianza con la de un
#' muestreo aleatorio simple. Esta reconstrucción se contrastó con 24
#' estimaciones, errores estándar, CV y DEFF oficiales de Lima Metropolitana para octubre-diciembre de 2024 y 2025,
#' y con ocho estimaciones y CV de ingreso anual nacional de 2024. Los estimados
#' y CV se reproducen al redondeo publicado. El contraste respalda el cálculo
#' como aproximación, pero no demuestra que sea el algoritmo interno del INEI.
#'
#' No se aplica corrección por población finita porque los microdatos públicos
#' no incluyen los totales del marco necesarios para cada etapa. Si solicitas
#' inferencia y faltan identificadores requeridos de estrato o UPM, la función
#' se detiene e indica qué información necesitas completar. Para una variante
#' documentada sin estrato explícito se puede usar `var_strata = NA`.
#'
# nolint start: line_length_linter.
#' @references
#' INEI. Ficha técnica EPEN 2024.
#' <https://proyectos.inei.gob.pe/iinei/srienaho/Descarga/DocumentosMetodologicos/2024-156/Ficha_Tecnica.pdf>
#'
#' INEI. Diccionario EPEN 2024.
#' <https://proyectos.inei.gob.pe/iinei/srienaho/Descarga/DocumentosMetodologicos/2024-156/Diccionario.pdf>
#'
#' INEI. Errores muestrales EPEN, octubre-diciembre 2024.
#' <https://proyectos.inei.gob.pe/iinei/srienaho/Descarga/DocumentosMetodologicos/2024-45/Error_Muestral_por_Trimestre.pdf>
#'
#' INEI. Perú: Indicadores del Mercado Laboral a nivel departamental, 2022-2024.
#' <https://www.inei.gob.pe/media/MenuRecursivo/publicaciones_digitales/Est/Lib2029/libro.pdf>
# nolint end
#'
#' @seealso [resumen_nacional()] para indicadores precalculados (incluyendo
#'   tasas de desempleo y actividad). [indicadores_epen] para el conjunto de datos
#'   interno con indicadores precalculados.
#'
#' @export
#'
#' @examples
#' # Ingreso promedio nacional con la muestra interna
#' indicadores(muestra_epen_2024, "ingreso_promedio")
#'
#' # Ingreso promedio por sexo
#' indicadores(muestra_epen_2024, "ingreso_promedio", por = "sex")
#'
#' \dontrun{
#' epen_2024 <- descargar(year = 2024)
#'
#' # Ingreso por ámbito departamental EPEN; Lima requiere su división
#' indicadores(
#'   epen_2024,
#'   "ingreso_promedio",
#'   por = c("CCDD", "DIVISION_LIMA")
#' )
#'
#' # Horas trabajadas por sector institucional
#' indicadores(epen_2024, "horas_promedio", por = "C311")
#' }
indicadores <- function(data,
                        indicador,
                        por        = NULL,
                        var_strata = NULL,
                        var_psu    = NULL,
                        var_peso   = NULL,
                        var_estado = NULL,
                        codigo_ocupado = "1",
                        var_indicador = NULL,
                        incluir_inferencia = FALSE) {
  .validar_consulta(data, indicador, por, incluir_inferencia)
  var_peso <- .resolver_peso(data, var_peso)
  data <- .seleccionar_ocupados(data, var_estado, codigo_ocupado)
  variable <- .variable_indicador(data, indicador, var_indicador)
  data <- .preparar_medidas(data, indicador, variable, var_peso)
  .informar_exclusiones(data)

  # Una clave numérica evita que svyby descarte los NA de la agrupación.
  grupos <- dplyr::ungroup(data)
  if (!is.null(por)) {
    grupos <- dplyr::group_by(data, dplyr::across(dplyr::all_of(por)), .drop = TRUE)
    data$.grupo_empler <- dplyr::group_indices(grupos)
  }
  auditoria <- .resumir_auditoria_indicadores(grupos)
  diseno <- .diseno_indicador(data, incluir_inferencia, var_psu, var_strata)
  .estimar_indicador(diseno, indicador, por, auditoria, incluir_inferencia)
}

.validar_consulta <- function(data, indicador, por, incluir_inferencia) {
  indicadores_validos <- c("ingreso_promedio", "horas_promedio", "ingreso_mediano")

  if (!indicador %in% indicadores_validos) {
    cli::cli_abort(c(
      "'{indicador}' no es un indicador valido.",
      "i" = "Opciones: {.val {indicadores_validos}}",
      "i" = "Para tasas de desempleo/actividad usa {.fn resumen_nacional}."
    ))
  }

  if (!is.data.frame(data)) {
    cli::cli_abort("{.arg data} debe ser un data.frame.")
  }
  if (nrow(data) == 0L) {
    cli::cli_abort("{.arg data} no contiene filas.")
  }
  if (!is.logical(incluir_inferencia) || length(incluir_inferencia) != 1L ||
        is.na(incluir_inferencia)) {
    cli::cli_abort("{.arg incluir_inferencia} debe ser `TRUE` o `FALSE`.")
  }
  if (!is.null(por)) {
    faltan_por <- setdiff(por, names(data))
    if (length(faltan_por) > 0L) {
      cli::cli_abort(c(
        "No se encontraron todas las variables de agrupacion.",
        "x" = "Faltan: {.field {faltan_por}}."
      ))
    }
  }
}

.seleccionar_ocupados <- function(data, var_estado, codigo_ocupado) {
  # Universo: todos los indicadores admitidos se definen para ocupados.
  var_estado <- var_estado %||% .detectar_var(
    data,
    c("labor_status_code", "OCUP300")
  )
  n_entrada <- nrow(data)
  if (!is.null(var_estado)) {
    if (!var_estado %in% names(data)) {
      cli::cli_abort(
        "La variable de condicion {.field {var_estado}} no existe en {.arg data}."
      )
    }
    estado <- trimws(as.character(data[[var_estado]]))
    es_ocupado <- !is.na(estado) & estado == as.character(codigo_ocupado)
    data <- data[es_ocupado, , drop = FALSE]
    if (nrow(data) == 0L) {
      cli::cli_abort(c(
        "No quedaron personas ocupadas.",
        "i" = "Se uso {.field {var_estado}} == {.val {codigo_ocupado}}."
      ))
    }
    if (nrow(data) < n_entrada) {
      cli::cli_inform(
        "Se conservaron {nrow(data)} de {n_entrada} filas del universo ocupado."
      )
    }
  }
  data
}

.variable_indicador <- function(data, indicador, var_indicador) {
  # Variable objetivo. Los nombres por defecto corresponden a las definiciones
  # publicadas por el INEI, no solo a la ocupacion principal.
  if (is.null(var_indicador)) {
    candidatos_indicador <- switch(indicador,
      ingreso_promedio = c("labor_income_work_weighted", "ingtrabw"),
      ingreso_mediano = c("labor_income_work_weighted", "ingtrabw"),
      horas_promedio = c("hours_week_total", "whoraT")
    )
    var_indicador <- .detectar_var(data, candidatos_indicador)
  }
  if (is.null(var_indicador)) {
    cli::cli_abort(c(
      "No se encontro la variable necesaria para {.val {indicador}}.",
      "i" = "Indicala expresamente con {.arg var_indicador}.",
      "i" = paste0(
        "No se sustituye automaticamente por una variable de la ocupacion ",
        "principal porque mide otro concepto."
      )
    ))
  }
  if (!var_indicador %in% names(data)) {
    cli::cli_abort(
      "La variable del indicador {.field {var_indicador}} no existe en {.arg data}."
    )
  }
  var_indicador
}

.preparar_medidas <- function(data, indicador, var_indicador, var_peso) {
  peso <- .normalizar_numero(data[[var_peso]])
  valor <- .normalizar_numero(data[[var_indicador]])
  data$.peso <- peso$valor
  data$.valor <- valor$valor
  data$.peso_faltante <- peso$falta
  data$.peso_invalido <- peso$invalido | (!peso$falta & peso$valor <= 0)
  data$.indicador_faltante <- valor$falta
  data$.indicador_invalido <- valor$invalido
  data$.fuera_definicion <- FALSE
  if (indicador %in% c("ingreso_promedio", "ingreso_mediano")) {
    data$.fuera_definicion <- !valor$falta & !valor$invalido & valor$valor <= 0
  }
  data$.peso_valido <- !data$.peso_faltante & !data$.peso_invalido
  data$.valor_valido <- !data$.indicador_faltante &
    !data$.indicador_invalido & !data$.fuera_definicion
  data$.usar_indicador <- data$.peso_valido & data$.valor_valido
  data
}

.informar_exclusiones <- function(data) {
  if (!any(data$.usar_indicador)) {
    cli::cli_abort("No quedaron observaciones validas para calcular el indicador.")
  }

  n_peso_excluido <- sum(!data$.peso_valido)
  if (n_peso_excluido > 0L) {
    cli::cli_warn(
      "{n_peso_excluido} filas no participan por peso ausente o invalido."
    )
  }
  n_valor_excluido <- sum(data$.peso_valido & !data$.valor_valido)
  if (n_valor_excluido > 0L) {
    cli::cli_warn(
      "{n_valor_excluido} filas con peso valido no participan por el valor del indicador."
    )
  }
}

.diseno_indicador <- function(data, incluir_inferencia, var_psu, var_strata) {
  # Solo los pesos validos entran al diseno. El indicador se estima como un
  # dominio para conservar la estructura muestral de las demas filas ocupadas.
  data_diseno <- data[data$.peso_valido, , drop = FALSE]
  if (incluir_inferencia) {
    diseno <- .diseno_inferencia(data_diseno, var_psu, var_strata)
  } else {
    diseno <- survey::svydesign(ids = ~1, weights = ~.peso, data = data_diseno)
  }
  diseno[data_diseno$.usar_indicador, ]
}

.diseno_inferencia <- function(data_diseno, var_psu, var_strata) {
  omitir_strata <- length(var_strata) == 1L && is.na(var_strata)
  if (omitir_strata) var_strata <- NULL
  if (!omitir_strata) {
    var_strata <- var_strata %||% .detectar_var(
      data_diseno, c("strata_code", "ESTRATO", "estrato")
    )
  }
  psu_detectada <- is.null(var_psu)
  var_psu <- var_psu %||% .detectar_var(
    data_diseno, c("cluster_id", "CONGLOMERADO", "CONGLOME", "conglome")
  )
  .validar_identificadores(data_diseno, var_psu, var_strata)
  # UPM compuesta: muestra + region + conglomerado. Solo se forma cuando la
  # UPM fue detectada automaticamente; una eleccion explicita se respeta.
  if (psu_detectada) {
    data_diseno <- .upm_compuesta(data_diseno, var_psu)
    var_psu <- ".upm"
  }
  .validar_upm(data_diseno, var_psu, var_strata)

  if (!is.null(var_strata)) {
    cli::cli_inform(
      c("i" = paste0(
        "Inferencia experimental: estrato {.field {var_strata}} y UPM ",
        "{.field {var_psu}}; ver {.code ?indicadores}."
      )),
      .frequency = "once", .frequency_id = "empleR_inferencia_experimental"
    )
    survey::svydesign(
      ids     = stats::reformulate(var_psu),
      strata  = stats::reformulate(var_strata),
      weights = ~.peso,
      data    = data_diseno,
      nest    = TRUE
    )
  } else {
    cli::cli_inform(
      c("i" = paste0(
        "Inferencia experimental sin estrato explicito y UPM ",
        "{.field {var_psu}}; ver {.code ?indicadores}."
      )),
      .frequency = "once", .frequency_id = "empleR_inferencia_sin_estrato"
    )
    survey::svydesign(
      ids = stats::reformulate(var_psu),
      weights = ~.peso,
      data = data_diseno
    )
  }
}

.validar_identificadores <- function(data_diseno, var_psu, var_strata) {
  .es_util <- function(v, data) {
    if (is.null(v) || !v %in% names(data)) return(FALSE)
    x <- data[[v]]
    !any(is.na(x) | trimws(as.character(x)) == "")
  }
  if (!.es_util(var_psu, data_diseno)) {
    cli::cli_abort(c(
      "No se puede calcular la inferencia con una UPM ausente o incompleta.",
      "i" = "Revisa {.arg var_psu} y los identificadores de la base."
    ))
  }
  if (!is.null(var_strata) &&
        !.es_util(var_strata, data_diseno)) {
    cli::cli_abort(c(
      "No se puede calcular la inferencia con estratos incompletos.",
      "i" = "No se imputan estratos faltantes.",
      "i" = paste0(
        "Usa {.code var_strata = NA} solo si la documentacion de la variante ",
        "respalda un diseno sin estrato explicito."
      )
    ))
  }
}

.validar_upm <- function(data_diseno, var_psu, var_strata) {
  if (length(unique(data_diseno[[var_psu]])) < 2L) {
    cli::cli_abort(
      "La inferencia requiere por lo menos dos UPM distintas."
    )
  }

  if (!is.null(var_strata)) {
    pares <- unique(data_diseno[, c(var_strata, var_psu), drop = FALSE])
    n_upm_por_estrato <- table(pares[[var_strata]])
    n_estratos_solitarios <- sum(n_upm_por_estrato == 1L)
    if (n_estratos_solitarios > 0L) {
      cli::cli_abort(c(
        "La base contiene {n_estratos_solitarios} estrato(s) con una sola UPM.",
        "i" = paste0(
          "El tratamiento oficial no esta documentado; no se aplica una ",
          "correccion automatica."
        )
      ))
    }
  }
}

.estimar_indicador <- function(diseno, indicador, por, auditoria, incluir_inferencia) {
  formula_var <- ~.valor

  # Calcular y devolver la estimacion; el error solo se agrega bajo solicitud.
  if (is.null(por)) {
    if (indicador == "ingreso_mediano") {
      res <- survey::svyquantile(
        formula_var, diseno, quantiles = 0.5, na.rm = TRUE, qrule = "math"
      )
    } else {
      res <- survey::svymean(formula_var, diseno, na.rm = TRUE)
    }
    # coef() funciona tanto para svymean como para svyquantile (survey >= 4.1)
    resultado <- data.frame(
      indicador  = indicador,
      estimado   = as.numeric(stats::coef(res))
    )
    if (incluir_inferencia) {
      resultado$error_std <- as.numeric(survey::SE(res))
    }
  } else {
    formula_por <- ~.grupo_empler
    if (indicador == "ingreso_mediano") {
      res <- survey::svyby(formula_var, by = formula_por, design = diseno,
                           FUN = survey::svyquantile, quantiles = 0.5,
                           na.rm = TRUE, qrule = "math")
    } else {
      res <- survey::svyby(formula_var, by = formula_por, design = diseno,
                           FUN = survey::svymean, na.rm = TRUE)
    }
    # La auditoría conserva incluso los grupos sin pesos o valores válidos.
    pos <- match(seq_len(nrow(auditoria)), res$.grupo_empler)
    resultado <- as.data.frame(auditoria[por])
    resultado$indicador <- indicador
    resultado$estimado <- as.numeric(stats::coef(res))[pos]
    if (incluir_inferencia) {
      resultado$error_std <- as.numeric(survey::SE(res))[pos]
    }
    auditoria <- auditoria[setdiff(names(auditoria), por)]
  }
  resultado <- dplyr::bind_cols(resultado, auditoria)
  attr(resultado, "inferencia") <- if (incluir_inferencia) {
    "experimental"
  } else {
    "no_calculada"
  }
  resultado
}


#' Consultar indicadores precalculados (EPEN/ENAHO)
#'
#' Por defecto devuelve las series anuales nacionales. Para consultar los
#' trimestres móviles de Lima Metropolitana, usa `variante = "lima_movil"`.
#' Incluye tasas de desempleo, actividad
#' y empleo. Las tasas de actividad y empleo usan como denominador la población
#' en edad de trabajar (PET); la de desempleo usa la población económicamente
#' activa (PEA), formada por ocupados y desocupados.
#'
#' @param fuente `"EPEN"`, `"ENAHO"` o `"todas"` (por defecto).
#' @param year Filtrar por año. `NULL` devuelve todos los años.
#' @param variante Con `NULL` devuelve las series nacionales de EPEN
#'   (`"departamentos_anual"`) y ENAHO (`"anual"`) según la fuente elegida.
#'   Usa `"lima_movil"` para Lima Metropolitana (EPEN).
#'
#' @return Un `data.frame` con columnas:
#'   `source`, `survey_variant`, `ambito`, `year`, `period_label`,
#'   `activity_rate_pet`, `employment_rate_pet`, `unemployment_rate_pea`,
#'   `income_monthly_weighted_mean`, `hours_week_weighted_mean`, y más.
#'
#' @export
#'
#' @examples
#' # Comparar las consultas por ámbito
#' resumen_nacional("EPEN", year = 2024, variante = "lima_movil")
#' resumen_nacional(fuente = "EPEN")
#'
#' # Tasa de desempleo EPEN departamentos por año
#' resumen_nacional("EPEN", variante = "departamentos_anual") |>
#'   subset(select = c(year, unemployment_rate_pea, activity_rate_pet))
resumen_nacional <- function(fuente = "todas", year = NULL, variante = NULL) {
  datos <- indicadores_epen
  datos$ambito <- ifelse(datos$survey_variant == "lima_movil",
                         "Lima Metropolitana", "Nacional")
  if (is.null(variante)) {
    datos <- datos[datos$survey_variant %in% c("anual", "departamentos_anual"), ]
  }

  if (fuente != "todas") {
    datos <- datos[toupper(datos$source) == toupper(fuente), ]
  }
  if (!is.null(year)) {
    datos <- datos[datos$year %in% year, ]
  }
  if (!is.null(variante)) {
    datos <- datos[datos$survey_variant == variante, ]
  }

  if (nrow(datos) == 0) {
    cli::cli_warn("No se encontraron indicadores con los filtros aplicados.")
  }

  datos
}


# Helpers internos --------------------------------------------------------

#' @noRd
`%||%` <- function(x, y) if (!is.null(x)) x else y

#' @noRd
.upm_compuesta <- function(data, var_psu) {
  var_muestra <- .detectar_var(data, c("sample_id", "MUESTRA"))
  var_region  <- .detectar_var(data, c("region_code", "CCDD", "REGION"))
  if (is.null(var_muestra) || is.null(var_region)) {
    cli::cli_abort(c(
      "La UPM automatica requiere muestra, region y conglomerado.",
      "i" = "Si ya tienes una UPM completa, indica su columna con {.arg var_psu}."
    ))
  }
  for (campo in c(var_muestra, var_region, var_psu)) {
    valores <- trimws(as.character(data[[campo]]))
    if (any(is.na(valores) | valores == "")) {
      cli::cli_abort("UPM incompleta: faltan valores en {.field {campo}}.")
    }
  }
  data$.upm <- paste(data[[var_muestra]], data[[var_region]], data[[var_psu]], sep = "|")
  data
}

#' @noRd
.detectar_var <- function(data, candidatos) {
  encontrada <- intersect(candidatos, names(data))
  if (length(encontrada) == 0) return(NULL)
  encontrada[1]
}

#' @noRd
.resolver_peso <- function(data, var_peso, opcional = FALSE) {
  if (is.null(var_peso)) {
    var_peso <- .detectar_peso(data)
    if (opcional && is.null(var_peso)) return(NULL)
  }
  if (!is.character(var_peso) || length(var_peso) != 1L || is.na(var_peso)) {
    cli::cli_abort(c(
      "No se encontro variable de factor de expansion (peso).",
      "i" = "Especificala con {.arg var_peso}."
    ))
  }
  if (!var_peso %in% names(data)) {
    cli::cli_abort("La variable de peso {.field {var_peso}} no existe en {.arg data}.")
  }
  var_peso
}

.detectar_peso <- function(data) {
  candidatos_peso <- intersect(
    c("weight", "FAC300_ANUAL", "FAC_T300", "FACTOR07", "FACTOR", "fexp"),
    names(data)
  )
  if (length(candidatos_peso) > 1L) {
    cli::cli_abort(c(
      "Se encontraron varios factores de expansion.",
      "x" = "Candidatos: {.field {candidatos_peso}}.",
      "i" = "Elige el que corresponde al periodo con {.arg var_peso}."
    ))
  }
  if (length(candidatos_peso)) candidatos_peso[[1L]] else NULL
}

#' @noRd
.normalizar_numero <- function(x) {
  texto <- trimws(as.character(x))
  falta <- is.na(x) | texto %in% c("", "NA", "N/A")
  valor <- suppressWarnings(as.numeric(texto))
  invalido <- !falta & (is.na(valor) | !is.finite(valor))
  valor[falta | invalido] <- NA_real_
  list(valor = valor, falta = falta, invalido = invalido)
}

#' @noRd
.resumir_auditoria_indicadores <- function(x) {
  dplyr::summarise(
    x,
    .groups = "drop",
    n_universo = dplyr::n(),
    n_estimacion = sum(.data$.usar_indicador),
    n_sin_peso = sum(.data$.peso_faltante),
    n_peso_invalido = sum(.data$.peso_invalido),
    n_sin_indicador = sum(.data$.indicador_faltante),
    n_indicador_invalido = sum(.data$.indicador_invalido),
    n_fuera_definicion = sum(.data$.fuera_definicion),
    poblacion_representada = sum(
      ifelse(.data$.usar_indicador, .data$.peso, 0),
      na.rm = TRUE
    )
  )
}
