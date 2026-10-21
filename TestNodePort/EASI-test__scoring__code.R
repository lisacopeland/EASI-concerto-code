concerto.log("hi from EASI-test__scoring__code.R")

runPraxisCompositeScoring <- function(settings, participant_id) {
  scoringModuleName <- "EASI-scoring-composite"
  scoringResult <- concerto.test.run(scoringModuleName, list(
    settings = settings,
    participant_id = participant_id
  ))
}

# updated discontinue/discontinueReason for the current test
runReactivityCompositeScoring <- function(settings, participant_id) {
  scoringModuleName <- "EASI-scoring-reactivity"
  scoringResult <- concerto.test.run(scoringModuleName, list(
    settings = settings,
    participant_id = participant_id
  ))
}


getCompositeGroups <- function(compositeGroup) {

    if (is.null(compositeGroup) ||
        length(compositeGroup) == 0 ||
        is.na(compositeGroup) ||
        compositeGroup == "") {
        return(character(0))
    }

    trimws(strsplit(compositeGroup, ",")[[1]])
}

items$test <- test$code
responses$test <- test$code

settings$testIteration <- session$testIteration
if (concerto$globals$easi$lib$isValid(settings$scoringalgo)) {
  scores <- concerto$globals$easi$lib$calcScores(responses, items, settings)
}

if (is.null(scores)) {
  concerto.log("No scores returned from scoring module")
  scores <- list()
} else {
   concerto$globals$easi$lib$updateScoreTable(test$code, session$id, settings$participantId, scores)
}
compositeGroups <- getCompositeGroups(test$compositeGroup)

if ("PRAXIS" %in% compositeGroups) {
    # PRAXIS
     runPraxisCompositeScoring(settings, session$participant_id)
}

if ("REACTIVITY" %in% compositeGroups) {
    concerto.log("hi from test scoring code - going to invoke reactivity scoring")
    settings$testCode <- test$code
    settings$discontinued <- testStatus$discontinued
    settings$discontinueReason <- testStatus$discontinueReason
    runReactivityCompositeScoring(settings, session$participant_id)
}
