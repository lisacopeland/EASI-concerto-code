concerto.log("hi from initialize!")

concerto.table.query(
  "UPDATE EASI_participants SET lastAssessmentDate=NOW() WHERE id='{{id}}'",
  list(id = participant$id)
)

# responses
responsesTable <- paste0(test$code, "_responses")
responses <- concerto.table.query(
  "SELECT * FROM {{responsesTable}} WHERE session_id='{{id}}'",
  list(responsesTable = responsesTable, id = session$id)
)

# scores
scoresTable <- paste0(test$code, "_scores")
scoresRecords <- concerto.table.query(
  "SELECT * FROM {{scoresTable}} WHERE session_id='{{id}}'",
  list(scoresTable = scoresTable, id = session$id)
)

scores <- list()

for (i in seq_len(nrow(scoresRecords))) {
  record <- scoresRecords[i, ]
  scores[[record$name]] <- record$value
}

# items
itemTable <- paste0(test$code, "_items")
stemTransCol <- lib$getTransCol(itemTable, "stem", language)
questionTransCol <- lib$getTransCol(itemTable, "question", language)
optionLabel1TransCol <- lib$getTransCol(itemTable, "optionLabel1", language)
optionLabel2TransCol <- lib$getTransCol(itemTable, "optionLabel2", language)
optionLabel3TransCol <- lib$getTransCol(itemTable, "optionLabel3", language)
optionLabel4TransCol <- lib$getTransCol(itemTable, "optionLabel4", language)
optionLabel5TransCol <- lib$getTransCol(itemTable, "optionLabel5", language)

hasGroups <- !is.null(test$hasGroups) &&
  !is.na(test$hasGroups) &&
  as.integer(test$hasGroups) == 1

orderBySql <- if (hasGroups) {
  "ORDER BY groupId ASC, stimulusId ASC, itemOrder ASC, id ASC"
} else {
  "ORDER BY stimulusId ASC, itemOrder ASC, id ASC"
}


items <- concerto.table.query(
  paste0("
SELECT
*,
IFNULL({{stemTransCol}}, stem) stem_trans,
IFNULL({{questionTransCol}}, question) question_trans,
IFNULL({{optionLabel1TransCol}}, optionLabel1) optionLabel1_trans,
IFNULL({{optionLabel2TransCol}}, optionLabel2) optionLabel2_trans,
IFNULL({{optionLabel3TransCol}}, optionLabel3) optionLabel3_trans,
IFNULL({{optionLabel4TransCol}}, optionLabel4) optionLabel4_trans,
IFNULL({{optionLabel5TransCol}}, optionLabel5) optionLabel5_trans
FROM {{itemTable}}
WHERE enabled=1 ", orderBySql),
  list(
    itemTable = itemTable,
    stemTransCol = stemTransCol,
    questionTransCol = questionTransCol,
    optionLabel1TransCol = optionLabel1TransCol,
    optionLabel2TransCol = optionLabel2TransCol,
    optionLabel3TransCol = optionLabel3TransCol,
    optionLabel4TransCol = optionLabel4TransCol,
    optionLabel5TransCol = optionLabel5TransCol
  )
)

if (is.null(items) || nrow(items) == 0) {
  stop("initialize query for items failed")
}

if (nrow(responses) > 0) {
  answeredItemsIndices <- which(items$id %in% responses$item_id)

  answeredItems <- items[answeredItemsIndices, , drop = FALSE]
  unansweredItems <- items[-answeredItemsIndices, , drop = FALSE]

  unansweredItems <- unansweredItems[
    unansweredItems$enabled == 1, ,
    drop = FALSE
  ]

  items <- rbind(answeredItems, unansweredItems)
}

childsAgeInYears <- lib$getAgeYears(participant$dateOfBirth, session$dateAssessment)
concerto.log(paste0("date of birth: ", participant$dateOfBirth, " dateAssessment: ", session$dateAssessment, " age: ",childsAgeInYears ))
settings <- lib$getSettings(test, participant$id, session$participantMonths, childsAgeInYears)

.branch <- "intro"
instructionsAvailable <- 1
if (is.na(test$instructionsTranscript) && is.na(test$instructionsFile)) {
  .branch <- "assessment"
  instructionsAvailable <- 0
}
