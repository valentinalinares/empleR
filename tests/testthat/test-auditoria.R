test_that("los empates conservan su grupo y el universo del ejemplo", {
  d <- suppressMessages(ia_exposicion(cno(muestra_epen_2024), incluir_tipo = TRUE))
  a <- suppressWarnings(indicadores(d, "ingreso_promedio", por = "ia_tipo"))
  expect_equal(sum(a$n_universo), nrow(d))
  expect_equal(a$n_universo[is.na(a$ia_tipo)], 142L)
  expect_equal(a$n_estimacion[is.na(a$ia_tipo)], 138L)
  expect_equal(sum(a$n_estimacion), 1872L)
  expect_equal(round(a$estimado[!is.na(a$ia_tipo) & a$ia_tipo == "A"], 3), 1901.539)
})

test_that("cada combinación observada conserva su conteo aunque no pueda estimarse", {
  x <- data.frame(g = c("a", "a", NA, NA, "b", "c"), h = c(1, 1, 1, 2, 1, NA),
                  weight = c(1, 3, 1, 1, NA, 1), ingtrabw = c(2, 6, 8, 9, 7, 0))
  r <- suppressWarnings(indicadores(x, "ingreso_promedio", por = c("g", "h")))
  expect_equal(nrow(r), 5L)
  expect_equal(sum(r$n_universo), 6L)
  expect_equal(r$estimado[r$g %in% "a"], 5)
  expect_setequal(r$estimado[is.na(r$g)], c(8, 9))
  expect_equal(sum(is.na(r$estimado)), 2L)
  expect_true(all(r$n_estimacion[is.na(r$estimado)] == 0))
})

test_that("la UPM automática requiere todas las partes y respeta la explícita", {
  x <- data.frame(weight = 1, ingtrabw = 1:6, cluster_id = 1:6,
                  sample_id = c(rep(1, 5), NA), region_code = "01")
  inferir <- function(d, ...) {
    suppressMessages(indicadores(d, "ingreso_promedio", incluir_inferencia = TRUE, ...))
  }
  expect_error(inferir(x), "UPM")
  expect_equal(indicadores(x, "ingreso_promedio")$estimado, 3.5)
  expect_true(is.finite(inferir(x, var_psu = "cluster_id")$error_std))
  x$sample_id <- 1
  x$region_code[1] <- "  "
  expect_error(inferir(x), "UPM")
  x$region_code <- NULL
  expect_error(inferir(x), "UPM")
})

test_that("el total nacional nunca incluye los trimestres de Lima", {
  pais <- resumen_nacional()
  lima <- resumen_nacional("EPEN", variante = "lima_movil")
  expect_true(all(pais$ambito == "Nacional"))
  expect_false(any(pais$survey_variant == "lima_movil"))
  expect_equal(unique(lima$ambito), "Lima Metropolitana")
  expect_equal(nrow(lima) + nrow(pais), nrow(indicadores_epen))
})

test_that("cobertura distingue pesos, respeta factores de R y conserva faltantes", {
  z <- data.frame(ia_cobertura = c("con_score", "sin_score"),
                  g = "x", weight = c(10, -2), FAC300_ANUAL = c(3, 4))
  expect_error(cobertura(z, "g"), "var_peso")
  expect_warning(a <- cobertura(z, "g", "weight"), "peso")
  expect_equal(a$pct_poblacion, c(100, 0))
  expect_equal(sum(a$n), 2)
  expect_equal(sum(a$n_peso_invalido), 1)
  z$weight <- factor(c("10", "200"))
  expect_equal(cobertura(z, "g", "weight")$poblacion, c(10, 200))
  z$g[1] <- NA
  expect_equal(sum(cobertura(z, "g", "FAC300_ANUAL")$n), 2)
  z$weight <- c(Inf, NA)
  expect_warning(b <- cobertura(z, "g", "weight"), "peso")
  expect_true(all(is.na(b$pct_poblacion)))
  expect_equal(sum(b$n_sin_peso), 1)
  expect_error(cobertura(z, "g", "inexistente"), "inexistente")
})

test_that("sin factor se conservan los conteos y no se atribuye población", {
  x <- data.frame(ia_cobertura = c("con_score", "sin_score"))
  a <- suppressMessages(cobertura(x))
  expect_equal(sum(a$n), 2L)
  expect_true(all(is.na(a$poblacion)))
  expect_true(all(is.na(a$n_sin_peso)))
  x$FAC_T300 <- c(0, 30)
  expect_warning(b <- cobertura(x), "peso")
  expect_equal(b$pct_poblacion, c(0, 100))
  x$FAC300_ANUAL <- c(20, 40)
  expect_error(cobertura(x), "var_peso")
})

test_that("las claves crudas de Lima conservan el error estándar por dominio", {
  x <- data.frame(MUESTRA = 1, REGION = "15", CONGLOMERADO = 1:8,
                  fa_ond24 = 1, ingtrabw = 1:8, g = rep(c(NA, "A"), each = 4))
  r <- suppressMessages(indicadores(
    x, "ingreso_promedio", por = "g", incluir_inferencia = TRUE,
    var_strata = NA, var_peso = "fa_ond24"
  ))
  expect_equal(r$estimado[is.na(r$g)], 2.5)
  expect_equal(r$estimado[!is.na(r$g)], 6.5)
  expect_true(all(is.finite(r$error_std)))
  expect_equal(r$error_std[1], r$error_std[2])
})

test_that("la agrupación para el mapa conserva los 25 ámbitos, incluidos los de fuera de Lima", {
  d <- muestra_epen_2024
  r <- suppressWarnings(indicadores(d, "ingreso_promedio", por = c("region_code", "division_lima")))
  expect_equal(nrow(r), 25L)
  expect_equal(sum(r$n_universo), nrow(d))
  expect_equal(sum(is.na(r$division_lima)), 23L)
  expect_true(all(is.finite(r$estimado)))
  expect_no_warning(mapa(r, "estimado", tipo = "ggplot"))
})
