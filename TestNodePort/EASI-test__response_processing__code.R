concerto.log("Hi from response processing")

# call createSql with the provided data
responseTable <- paste0(test$code, "_responses")

direction <- 0
if (response$buttonPressed == "next") {
  direction <- 1
}
if (settings$cangoback == 1 && response$buttonPressed == "previous") {
  direction <- -1
}

submitted <- direction
responseList <- concerto$globals$easi$responsesLib$createResponseList(response$itemResponses, selectedItems, settings$ageExcludedItemIds)
insertSql <- concerto$globals$easi$responsesLib$createSql(responseList, session$id, response$timeTaken, responseTable, submitted)

# delete the old responses
concerto.table.query("DELETE FROM {{responseTable}} WHERE session_id='{{session_id}}'", list(
  responseTable = responseTable,
  session_id = session$id
))

# call the query to insert the new responses
concerto.table.query(insertSql)


# Pass this stuff along to the next thing in the flow
responses <- concerto.table.query("SELECT * FROM {{responseTable}} WHERE session_id='{{session_id}}'", list(responseTable = responseTable, session_id = session$id))
testStatus <- response$testStatus
