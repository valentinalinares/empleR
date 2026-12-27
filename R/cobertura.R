#' Cobertura de la homologación ocupacional y del índice de IA
#'
#' Resume, por encuesta y año, cuántas observaciones y cuánta población
#' ponderada tienen puntaje de IA, y por qué falta en el resto. Distingue la
#' falta de homologación CO-95 -> CNO 2015 (EPE) de la falta de puntaje en el
#' índice. Revisar este resumen es un paso previo a comparar EPE y EPEN.
#'
#' @param data `data.frame` procesado con [cno()] e [ia_exposicion()].
#' @param por Variables de agrupación. Por defecto, la encuesta (`source`, o
#'   la derivada de `clasificador`: CO-95 = EPE, CNO 2015 = EPEN) y el año.
#' @param var_peso Factor de expansión. Si es `NULL` se detecta (`weight`,
#'   `FAC300_ANUAL`, `FAC_T300`, `FACTOR07`, `FACTOR`, `fexp`). Si hay varios,
#'   elige el que corresponde al periodo. Sin factor solo se
#'   reportan observaciones. En la EPE (`fa_def19`, `fa_def21`) el factor
#'   depende del periodo y hay que indicarlo.
#'
#' @return Un `data.frame` con una fila por grupo, estado y detalle:
#'   \describe{
#'     \item{estado}{`"con_score"`, `"sin_score"`, `"codigo_no_encontrado"`,
#'       `"sin_homologacion"` o `"sin_codigo"` (ver [ia_exposicion()]).}
#'     \item{detalle}{En bases EPE, el motivo según `homologacion_estado`:
#'       para `"sin_homologacion"`, `multiples_destinos`,
#'       `discrepancia_fuente`, `ocupacion_no_especificada` o
#'       `codigo_no_encontrado`; para `"sin_codigo"`, `sin_codigo` o
#'       `formato_invalido`. En los demás casos, `NA`.}
#'     \item{n, pct_n}{Observaciones y porcentaje dentro del grupo.}
#'     \item{poblacion, pct_poblacion}{Población expandida y porcentaje dentro
#'       del grupo. El porcentaje queda en `NA` sin un denominador positivo.}
#'     \item{n_sin_peso, n_peso_invalido}{Filas con peso ausente o no válido.
#'       Solo suman población los pesos positivos y finitos. Sin columna de
#'       peso, los dos conteos y la población quedan en `NA`.}
#'   }
#'
#' @export
#'
#' @examples
#' muestra <- suppressWarnings(ia_exposicion(cno(muestra_epen_2024)))
#' cobertura(muestra)
cobertura <- function(data, por = NULL, var_peso = NULL) {
  if (!"ia_cobertura" %in% names(data)) {
    cli::cli_abort(c(
      "Falta la columna {.field ia_cobertura}.",
      "i" = "Aplica {.fn cno} e {.fn ia_exposicion} antes de {.fn cobertura}."
    ))
  }

  if (is.null(por)) {
    if (!"source" %in% names(data) && "clasificador" %in% names(data)) {
      data$encuesta <- ifelse(data$clasificador == "CO_95", "EPE", "EPEN")
    }
    por <- .por_defecto(data)
  }
  faltantes <- setdiff(por, names(data))
  if (length(faltantes) > 0) {
    cli::cli_abort("Variables de agrupacion inexistentes: {.val {faltantes}}.")
  }

  var_peso <- .resolver_peso(data, var_peso, opcional = TRUE)
  if (is.null(var_peso)) {
    cli::cli_inform(c("i" = "Sin factor de expansion: solo se reportan observaciones."))
    peso <- rep(NA_real_, nrow(data))
    falta <- invalido <- rep(NA, nrow(data))
  } else {
    numeros <- .normalizar_numero(data[[var_peso]])
    falta <- numeros$falta
    invalido <- numeros$invalido | (!falta & numeros$valor <= 0)
    peso <- numeros$valor
    peso[invalido] <- NA_real_
    if (anyNA(peso)) {
      cli::cli_warn("{sum(is.na(peso))} fila(s) con peso ausente o invalido no suman poblacion.")
    }
  }

  detalle <- rep(NA_character_, nrow(data))
  if ("homologacion_estado" %in% names(data)) {
    con_detalle <- data$ia_cobertura %in% c("sin_homologacion", "sin_codigo")
    detalle[con_detalle] <- data$homologacion_estado[con_detalle]
  }

  base <- data.frame(
    data[, por, drop = FALSE],
    estado  = data$ia_cobertura,
    detalle = detalle,
    .peso   = peso,
    .falta = falta,
    .invalido = invalido,
    stringsAsFactors = FALSE,
    check.names = FALSE
  )
  grupo <- if (length(por)) {
    dplyr::group_indices(dplyr::group_by(base, dplyr::across(dplyr::all_of(por))))
  } else {
    rep(1L, nrow(base))
  }

  resultado <- do.call(rbind, lapply(split(base, grupo), .resumir_grupo,
                                     por = por, con_peso = !is.null(var_peso)))

  orden_estado <- c("con_score", "sin_score", "codigo_no_encontrado", "sin_homologacion", "sin_codigo")
  claves <- c(as.list(resultado[por]), list(match(resultado$estado, orden_estado), resultado$detalle))
  resultado <- resultado[do.call(order, claves), , drop = FALSE]
  rownames(resultado) <- NULL
  resultado
}


# Helpers internos --------------------------------------------------------

#' @noRd
.por_defecto <- function(data) {
  por <- c(
    intersect(c("source", "encuesta"), names(data))[1],
    .buscar_nombre(names(data), .vars_year)
  )
  por[!is.na(por)]
}

#' @noRd
.resumir_grupo <- function(g, por, con_peso) {
  total_n   <- nrow(g)
  total_pob <- sum(g$.peso, na.rm = TRUE)
  celdas <- split(g, list(g$estado, ifelse(is.na(g$detalle), "", g$detalle)), drop = TRUE)
  do.call(rbind, lapply(celdas, function(cel) {
    pob <- sum(cel$.peso, na.rm = TRUE)
    data.frame(
      cel[1, por, drop = FALSE],
      estado        = cel$estado[1],
      detalle       = cel$detalle[1],
      n             = nrow(cel),
      n_sin_peso = sum(cel$.falta),
      n_peso_invalido = sum(cel$.invalido),
      pct_n         = round(100 * nrow(cel) / total_n, 2),
      poblacion     = if (con_peso) pob else NA_real_,
      pct_poblacion = if (con_peso && total_pob > 0) round(100 * pob / total_pob, 2) else NA_real_,
      stringsAsFactors = FALSE,
      check.names = FALSE
    )
  }))
}
