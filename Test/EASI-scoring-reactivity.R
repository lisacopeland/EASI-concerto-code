getReactivityResponses <- function(testCode, trait, participantId, testIteration, currentTest, sessionId) {
    if (testCode == currentTest) {
        sessionFilter <- paste0(
            "s.id = '", sessionId, "'"
        )
    } else {
        sessionFilter <- paste0(
            "s.participant_id = '", participantId, "'",
            " AND s.testIteration = '", testIteration, "'",
            " AND s.status = 2"
        )
    }

    sql <- paste0(
        "SELECT
       r.id AS responseId,
       r.trait,
       r.value,
       s.participant_id AS participantId,
       s.id AS sessionId,
       s.testIteration,
       s.discontinued,
       s.discontinueReason
     FROM ", testCode, "_responses AS r
     INNER JOIN ", testCode, "_sessions AS s
       ON r.session_id = s.id
     WHERE ", sessionFilter, "
       AND r.trait = '{{trait}}'"
    )

    results <- concerto.table.query(
        sql,
        list(
            participantId = participantId,
            testIteration = testIteration,
            trait = trait
        )
    )

    if (is.null(results) || nrow(results) == 0) {
        return(list(
            list(
                testCode = testCode,
                participantId = participantId,
                sessionId = NA,
                testIteration = testIteration,
                responseId = NA,
                trait = trait,
                strong = 0,
                mild = 0,
                discontinued = FALSE,
                discontinueReason = NULL,
                administered = FALSE
            )
        ))
    }

    responses <- lapply(seq_len(nrow(results)), function(i) {
        responseValue <- jsonlite::fromJSON(
            as.character(results$value[i])
        )

        list(
            testCode = testCode,
            participantId = results$participantId[i],
            sessionId = results$sessionId[i],
            testIteration = results$testIteration[i],
            responseId = results$responseId[i],
            trait = results$trait[i],
            strong = as.numeric(responseValue$strong),
            mild = as.numeric(responseValue$mild),
            possible = as.numeric(responseValue$possible),
            discontinued = as.logical(results$discontinued[i]),
            discontinueReason = results$discontinueReason[i],
            administered = TRUE
        )
    })

    return(responses)
}

updateScoreTable <- function(participant_id, testIteration, ratings) {
    scoresTable <- paste0("reactivity", "_scores")
    concerto.table.query("DELETE FROM {{scoresTable}} WHERE participant_id='{{participant_id}}' AND testIteration='{{testIteration}}'", list(scoresTable = scoresTable, participant_id = participant_id, testIteration = testIteration))

    if (is.list(ratings) && length(ratings) > 0) {
        insertSql <- concerto.table.insertParams("INSERT INTO {{scoresTable}} (trait, rating, testCode, timeCreated, participant_id, testIteration) VALUES ", list(scoresTable = scoresTable))
        scoreValuesSqlArray <- NULL
        for (rating in ratings) {
            scoreValuesSql <- concerto.table.insertParams("('{{trait}}', '{{rating}}', '{{testCode}}', NOW(), '{{participant_id}}', '{{testIteration}}')", list(
                trait = rating$trait,
                rating = rating$rating,
                testCode = rating$testCode,
                participant_id = participant_id,
                testIteration = settings$testIteration
            ))
            scoreValuesSqlArray <- c(scoreValuesSqlArray, scoreValuesSql)
        }

        insertSql <- paste0(insertSql, paste0(scoreValuesSqlArray, collapse = ","))
        concerto.table.query(insertSql)
    }
}

getRatingFromCounts <- function(strong, mild, thresholds) {
    concerto.log("hi from getRatingFromCounts")
    concerto.log(
        jsonlite::toJSON(thresholds, pretty = TRUE, auto_unbox = TRUE)
    )
    total <- strong + mild
    concerto.log(total, "Total")
    isDefinite <-
        (!is.null(thresholds$definiteStrong) &&
            strong >= thresholds$definiteStrong) ||
            (!is.null(thresholds$definiteMild) &&
                mild >= thresholds$definiteMild) ||
            (!is.null(thresholds$definiteTotal) &&
                total >= thresholds$definiteTotal)

    concerto.log(isDefinite, "isDefinite!")
    if (isDefinite) {
        concerto.log("returning Definite!")
        return("Definite")
    }

    if (total > 0) {
        concerto.log("returning possible, total > 0")
        return("Possible")
    }
    concerto.log("returning none")
    return("None")
}

getHypoRatingFromCounts <- function(possible, thresholds) {
    concerto.log("hi from getHypoRatingFromCounts")
    concerto.log(
        jsonlite::toJSON(thresholds, pretty = TRUE, auto_unbox = TRUE)
    )
    isPossible <-
        (!is.null(thresholds$possibleTotal) &&
            (possible >= thresholds$possibleTotal))

    if (isPossible) {
        concerto.log("returning possible")
        return("Possible")
    }
    concerto.log("returning none")
    return("None")
}

getReactivityRating <- function(test, responses) {
    if (length(responses) == 0) {
        return(NULL)
    }
    concerto.log("hi from getReactivityRating")
    concerto.log(
        jsonlite::toJSON(responses, pretty = TRUE, auto_unbox = TRUE)
    )
    firstResponse <- responses[[1]]

    testCode <- firstResponse$testCode
    trait <- firstResponse$trait
    construct <- test$construct
    if (!firstResponse$administered) {
        return(list(
            participantId = firstResponse$participantId,
            testIteration = firstResponse$testIteration,
            testCode = testCode,
            trait = trait,
            rating = "Not Administered"
        ))
    }

    if (construct == "Hyperreactivity") {
        if (isTRUE(settings$discontinued == 1) &&
            isTRUE("hyperreactivity" == settings$discontinueReason$value)) {
            rating <- "Definite"
        } else {
            strongTotal <- sum(sapply(responses, function(r) r$strong))
            mildTotal <- sum(sapply(responses, function(r) r$mild))
            rating <- getRatingFromCounts(strongTotal, mildTotal, test)
        }
    } else {
        possibleTotal <- sum(sapply(responses, function(r) r$possible))
        rating <- getHypoRatingFromCounts(possibleTotal, test)
    }

    return(list(
        participantId = firstResponse$participantId,
        testIteration = firstResponse$testIteration,
        testCode = testCode,
        trait = trait,
        rating = rating
    ))
}

getOverallReactivityRating <- function(traitRatings) {
    firstResponse <- traitRatings[[1]]
    ratings <- sapply(traitRatings, function(r) r$rating)

    if (any(ratings == "Definite")) {
        return(list(
            participantId = firstResponse$participantId,
            testIteration = firstResponse$testIteration,
            testCode = NULL,
            trait = trait,
            rating = "Definite"
        ))
    }

    if (any(ratings == "Possible")) {
        return(list(
            participantId = firstResponse$participantId,
            testIteration = firstResponse$testIteration,
            testCode = NULL,
            trait = trait,
            rating = "Possible"
        ))
    }
    if (any(ratings == "None")) {
        return(list(
            participantId = firstResponse$participantId,
            testIteration = firstResponse$testIteration,
            testCode = NULL,
            trait = trait,
            rating = "None"
        ))
    }
    return(list(
        participantId = firstResponse$participantId,
        testIteration = firstResponse$testIteration,
        testCode = NULL,
        trait = trait,
        rating = "Not Administered"
    ))
}

# you get settings, participant_id

concerto.log("hi from reactivity composite, here are the settings")
concerto.log(
    jsonlite::toJSON(settings, pretty = TRUE, auto_unbox = TRUE)
)

reactivityTests <- list(
    list(testCode = "TPL", trait = "Tactile hyperreactivity", construct = "Hyperreactivity", definiteStrong = 1, definiteMild = 4),
    list(testCode = "TPS", trait = "Tactile hyperreactivity", construct = "Hyperreactivity", definiteStrong = 1, definiteMild = 3),
    list(testCode = "TPD", trait = "Tactile hyperreactivity", construct = "Hyperreactivity", definiteStrong = 1, definiteMild = 4),
    list(testCode = "TPO", trait = "Tactile hyperreactivity", construct = "Hyperreactivity", definiteStrong = 1, definiteMild = 4),
    list(testCode = "SR", trait = "Tactile hyperreactivity", construct = "Hyperreactivity", definiteStrong = 1, definiteMild = 2),
    list(testCode = "AL", trait = "Auditory hyperreactivity", construct = "Hyperreactivity", definiteStrong = 1, definiteMild = 4),
    list(testCode = "SR", trait = "Auditory hyperreactivity", construct = "Hyperreactivity", definiteStrong = 1, definiteMild = 2),
    list(testCode = "SR", trait = "Gravitational hyperreactivity", construct = "Hyperreactivity", definiteStrong = 1, definiteMild = 3),
    list(testCode = "PC", trait = "Gravitational hyperreactivity", construct = "Hyperreactivity", definiteStrong = 1, definiteMild = 2),
    list(testCode = "SR", trait = "Olfactory hyperreactivity", construct = "Hyperreactivity", definiteStrong = 1, definiteMild = 3),
    list(testCode = "TPL", trait = "Tactile hyporeactivity", construct = "Hyporeactivity", possibleTotal = 1),
    list(testCode = "TPS", trait = "Tactile hyporeactivity", construct = "Hyporeactivity", possibleTotal = 1),
    list(testCode = "TPD", trait = "Tactile hyporeactivity", construct = "Hyporeactivity", possibleTotal = 1),
    list(testCode = "AL", trait = "Auditory hyporeactivity", construct = "Hyporeactivity", possibleTotal = 1)
)

ratings <- list()

# TODO: you need to use settings values for the test you just finished

for (test in reactivityTests) {
    responses <- getReactivityResponses(
        test$testCode,
        test$trait,
        participant_id,
        settings$testIteration,
        settings$testCode,
        settings$sessionId
    )

    rating <- getReactivityRating(test, responses)


    if (!is.null(rating)) {
        ratings[[length(ratings) + 1]] <- rating
    } else {
        concerto.log(paste0("Didnt get a rating for ", test$testCode, test$trait))
    }
}

ratingsByTrait <- split(
    ratings,
    sapply(ratings, function(r) r$trait)
)

overallRatings <- list()

for (trait in names(ratingsByTrait)) {
    traitRatings <- ratingsByTrait[[trait]]

    overallRating <- getOverallReactivityRating(traitRatings)

    if (!is.null(overallRating)) {
        ratings[[length(ratings) + 1]] <- overallRating
    }
}

updateScoreTable(participant_id, settings$testIteration, ratings)
