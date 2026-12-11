concerto$globals$easi <<- list(
    lib = lib,
    responsesLib = responsesLib
)
processSession <- function(session) {
    tryCatch(
        {
            markSessionStarted(session$id)
            concerto.table.query("START TRANSACTION")
rows <- jsonlite::fromJSON(
    session$payload,
    simplifyVector = FALSE
)

            data <- getDataForProcessSessionRows(rows, session$admin_id)
            items <- data$items
            row <- rows[[1]]

            testCode <- toupper(getTestCode(trimws(row[["Test Code"]])))
            itemCodes <- vapply(
                rows,
                function(row) as.character(row[["Test Item Code"]]),
                character(1)
            )

hyperTestItemCode <- paste0(tolower(testCode), "_hyper")
hypoTestItemCode <- paste0(tolower(testCode), "_hypo")

            isHyper <- grepl("_hyper_", itemCodes, ignore.case = TRUE)
            isHypo <- grepl("_hypo_", itemCodes, ignore.case = TRUE)

            hyperRows <- rows[isHyper]
            hypoRows <- rows[isHypo]

            regularRowIndices <- which(!(isHyper | isHypo))
            responses <- vector("list", length(regularRowIndices))

            for (i in seq_along(regularRowIndices)) {
                row <- rows[[regularRowIndices[i]]]
                itemCode <- row[["Test Item Code"]]
                value <- ""
                if (testCode == "SR") {
    value <- getSRReactivityValue(row[["Value"]])    
                } else {
                    value <- row[["Value"]]
                }

                skipped <- as.integer(
                    tolower(trimws(row[["Skipped"]])) %in% "yes"
                )
                skipReason <- ""
                if (skipped == 1) {
    skipReasonResult <- getSkipReason(row[["SkipReason"]])  
                }

                status <- row[["Status"]]
                item <- items[which(items$itemId == itemCode), , drop = FALSE]
                if (nrow(item) != 1) {
                    stop(paste("Unable to uniquely identify item:", itemCode))
                }

                item <- as.list(item)
                response <- list(
                    item_id = item$id,
                    skipped = skipped,
                    status = status
                )
                # Do stuff to create response
                if (skipped == 0) {
                    response$value <- value
                } else {
                    response$skipReason <- skipReasonResult
                }

                responses[[i]] <- response
            } # bottom of the for loop

 
if (length(hypoRows) > 0) {

    hypoTestItemId <- getItemId(items, hypoTestItemCode)

    hypoResponse <- makeHypoItem(hypoRows, hypoTestItemId)

    if (length(hypoResponse) > 0) {
        responses[[length(responses) + 1]] <- hypoResponse
    }
}

if (length(hyperRows) > 0) {

    hyperTestItemId <- getItemId(items, hyperTestItemCode)

    hyperResponse <- makeHyperItem(hyperRows, hyperTestItemId)

    if (length(hyperResponse) > 0) {
        responses[[length(responses) + 1]] <- hyperResponse
    }
}
            # now send everything to response processing
            childsAgeInYears <- concerto$globals$easi$lib$getAgeYears(data$participant$dateOfBirth, data$session$dateAssessment)
            ageFilteredItems <- concerto$globals$easi$lib$getAgeFilteredItems(childsAgeInYears, items)
            ageExcludedItemIds <- ageFilteredItems$ageExcludedItemIds
            concerto.log("ageExcludedIds:")
concerto.log(
  jsonlite::toJSON(ageExcludedItemIds, pretty = TRUE, auto_unbox = TRUE)
)
            selectedItems <- ageFilteredItems$selectedItems
            responseList <- concerto$globals$easi$responsesLib$createResponseList(responses, items, ageExcludedItemIds)

            # now create the sql
concerto.log("made it to createSql")            
            responseTable <- paste0(testCode, "_responses")
            insertSql <- concerto$globals$easi$responsesLib$createSql(responseList, data$session$id, 1, responseTable, 1)
            # delete the old responses
            concerto.table.query("DELETE FROM {{responseTable}} WHERE session_id='{{session_id}}'", list(
                responseTable = responseTable,
                session_id = data$session$id
            ))

            # call the query to insert the new responses
            concerto.table.query(insertSql)
            markSessionCompleted(session$id)
            concerto.table.query("COMMIT")
        },
        error = function(e) {
            errorMessage <- conditionMessage(e)
            concerto.log(errorMessage, "my life is ruined")
            concerto.table.query("ROLLBACK")
            markSessionFailed(session$id, errorMessage)
        }
    )
}

getTestCode <- function(rawTestCode) {

    testCode <- tolower(trimws(rawTestCode))

    if (testCode == "pf") {
        return("propf")
    }

    return(testCode)

}

getDataForProcessSessionRows <- function(rows, adminId) {
    # use the first row to get data for the session
    row <- rows[[1]]
    childId <- row[["Child Id"]]
    initials <- paste0(
        substr(childId, 1, 3),
        substr(childId, nchar(childId), nchar(childId))
    )
    sessionId <- row[["Session Id"]]
    dateOfBirth <- row[["Date of Birth"]]
    testCode <- toupper(getTestCode(trimws(row[["Test Code"]])))
    discontinued <- row[["Discontinued"]]
    discontinueReason <- row[["Discontinue Reason"]]
    dateAssessment <- row[["Test Date"]]

    tests <- concerto$globals$easi$lib$getTests()
    if (!(toupper(trimws(testCode)) %in% toupper(tests$code))) {
    stop(paste("Invalid test code:", testCode))
    }
    # Get the participant
participant <- concerto.table.query(
    "SELECT * FROM EASI_participants
     WHERE initials = '{{initials}}'",
    list(initials = initials)
)

   if (is.null(participant) || nrow(participant) == 0) {
        params <- list(
            initials = initials,
            dateOfBirth = dateOfBirth,
            countryOfResidence = "United States of America (the)",
            gender = "Female",
            languageCode = "en",
            email = "foo@msn.com",
            admin_id = adminId,
            customId = childId
        )

        concerto.table.query(
            "
            INSERT INTO EASI_participants SET
              customId = '{{customId}}',
              admin_id = '{{admin_id}}',
              initials = '{{initials}}',
              dateOfBirth = '{{dateOfBirth}}',
              countryOfResidence = '{{countryOfResidence}}',
              gender = '{{gender}}',
              valid = 1,
              languageCode = '{{languageCode}}',
              email = '{{email}}',
              diagnosesSelected = '[]',
              researchProjectSelected = '[]'
            ",
            params
        )
participant <- concerto.table.query(
    "SELECT * FROM EASI_participants
     WHERE initials = '{{initials}}'",
    list(initials = initials)
)
if (is.null(participant) || nrow(participant) != 1) {
    stop(paste("Unable to uniquely identify participant:", childId))
}

participant <- as.list(participant[1, , drop = FALSE])
    }

    sessions <- concerto.table.query(
    "SELECT * from {{testCode}}_sessions where participant_id = '{{participantid}}'",
    list(testCode = testCode, participantid = participant$id)
  )
    
    session <- sessions[which(sessions$externalSessionId == sessionId), , drop = FALSE]
    session <- if (nrow(session) > 0) {
        as.list(session[1, ])
    } else {
        NULL
    }

    if (is.null(session)) {
        testIteration <- max(
            c(-1L, sessions$testIteration),
            na.rm = TRUE
        ) + 1L

        itemsCompleted <- length(rows) - sum(vapply(
            rows,
            function(row) {
                isTRUE(row[["Skipped"]] == "1") &&
                    !isTRUE(
                        tolower(trimws(row[["SkipReason"]])) == "too difficult"
                    )
            },
            logical(1)
        ))

        participantMonths <- concerto$globals$easi$lib$getParticipantMonths(dateOfBirth, dateAssessment)

        discontinueReasonResult <- ""
        if (isTRUE(discontinued == 1)) {
    discontinueReasonResult <- jsonlite::toJSON(
        getSkipReason(row[["Discontinue Reason"]]),
        auto_unbox = TRUE
    )                    
        }

        params <- list(
            sessionTable = paste0(testCode, "_sessions"),
            admin_id = adminId,
            participant_id = participant$id,
            participantMonths = participantMonths,
            dateAssessment = dateAssessment,
            status = 2,
            token = paste0(
                sample(c(letters, LETTERS, 0:9), replace = TRUE),
                collapse = ""
            ),
            testIteration = testIteration,
            discontinued = as.integer(discontinued),
            discontinueReason = discontinueReasonResult,
            externalSessionId = sessionId,
            itemsCompleted = itemsCompleted
        )
        concerto.table.query(
            "
            INSERT INTO {{sessionTable}} SET
              participant_id = '{{participant_id}}',
              admin_id = '{{admin_id}}',
              timeCreated = NOW(),
              timeStarted = NOW(),
              timeFinished = NOW(),
              dateAssessment = '{{dateAssessment}}',
              participantMonths = '{{participantMonths}}',
              statusDescription = 'Submitted',
              status = '{{status}}',
              token = '{{token}}',
              testIteration = '{{testIteration}}',
              discontinued = '{{discontinued}}',
              discontinueReason = NULLIF('{{discontinueReason}}', ''),
              externalSessionId = '{{externalSessionId}}',
              itemsCompleted = '{{itemsCompleted}}'
            ",
            params
        )
        session <- concerto.table.query(
            "
            SELECT *
            FROM {{sessionTable}}
            WHERE externalSessionId = '{{externalSessionId}}'
              AND participant_id = '{{participant_id}}'
            ",
            params
        )
        session <- as.list(session[1, , drop = FALSE])
    }
    # now get the test items
    itemTable <- paste0(testCode, "_items")
    items <- concerto.table.query(
        paste0("
          SELECT
          * from {{itemTable}}
          WHERE enabled=1"),
        list(
            itemTable = itemTable
        )
    )
    if (is.na(items)) {
        stop(list("couldnt get items for ", itemTable))
    }

    list(
        participant = participant,
        session = session,
        items = items
    )
}

getItemId <- function(items, itemCode) {
    ids <- items$id[items$itemId == itemCode]

    if (length(ids) == 0) {
        return(NULL)
    }

    return(ids[[1]])
}

makeHypoItem <- function(hypoRows, hypoTestItemId) {
    if (length(hypoRows) == 0) {
        return(list())
    }
    hypoResponse <- hypoRows[[1]]

    value <- list(
        possible = as.character(hypoResponse[["Value"]])
    )
    skipped <- as.integer(
        tolower(trimws(hypoResponse[["Skipped"]])) %in% "yes"
    )
    # TODO All hypo/hyper items are required so really skipped should always be 0 and skipReason null
    response <- list(
        item_id = hypoTestItemId,
        skipped = skipped,
        status = hypoResponse[["Status"]],
        value = value
    )
}

makeHyperItem <- function(hyperRows, hyperTestItemId) {
    if (length(hyperRows) == 0) {
        return(list())
    }
    itemCodes <- vapply(
        hyperRows,
        function(x) x[["Test Item Code"]],
        character(1)
    )

    mildRow <- hyperRows[[which(grepl("mild", itemCodes))[1]]]
    strongRow <- hyperRows[[which(grepl("strong", itemCodes))[1]]]

    value <- list(
        mild = as.character(mildRow[["Value"]]),
        strong = as.character(strongRow[["Value"]])
    )

    skipped <- as.integer(
        tolower(trimws(mildRow[["Skipped"]])) %in% "yes"
    )
    
    # TODO All hypo/hyper items are required so really skipped should always be 0 and skipReason null
    response <- list(
        item_id = hyperTestItemId,
        skipped = skipped,
        status = mildRow[["Status"]],
        value = value
    )
}

getSRReactivityValue <- function(value) {
    normalized <- tolower(trimws(as.character(value)))

    switch(normalized,
        "none" = list(strong = "0", mild = "0"),
        "mild" = list(strong = "0", mild = "1"),
        "strong" = list(strong = "1", mild = "0"),
        stop(paste("Invalid SR reactivity value:", value))
    )
}

getSkipReason <- function(reasonString) {
    reasons <- list(
        "discontinued: exceeded ability" = list(
            label = "remaining_exceeded",
            value = "exceeded"
        ),
        "discontinued: hyperreactivity" = list(
            label = "hyperreactivity",
            value = "hyperreactivity"
        ),
        "discontinued: other reason" = list(
            label = "other_reason",
            value = "other"
        ),
        "other reason" = list(
            label = "other_reason",
            value = "other"
        ),
        "too difficult" = list(
            label = "item_exceeded",
            value = "exceeded"
        ),
        "exceeded ability" = list(
            label = "remaining_exceeded",
            value = "exceeded"
        ),
        "hyperreactivity" = list(
            label = "hyperreactivity",
            value = "hyperreactivity"
        )
    )

    key <- tolower(trimws(reasonString))
    reason <- reasons[[key]]

    if (is.null(reason)) {
        stop(paste("Unknown discontinue or skip reason:", reasonString))
    }

    return(reason)
}

markSessionStarted <- function(jobId) {
    concerto.table.query("
    UPDATE EASI_import_queue
    set status = 'processing',
    timeStarted =NOW()
    WHERE id = '{{id}}'", list(id = jobId))
}

markSessionCompleted <- function(jobId) {
    concerto.table.query("
    UPDATE EASI_import_queue
    set status = 'completed',
    timeFinished =NOW()
    WHERE id = '{{id}}'", list(id = jobId))
}

markSessionFailed <- function(jobId, errorMessage) {
    concerto.table.query("
    UPDATE EASI_import_queue
    set status = 'failed',
    errorMessage = '{{errorMessage}}',
    timeFinished =NOW()
    WHERE id = '{{id}}'", list(id = jobId, errorMessage = errorMessage))
}


sessions <- concerto.table.query("SELECT * from EASI_import_queue WHERE status = 'queued' ORDER by id")

for (i in seq_len(nrow(sessions))) {
    session <- as.list(sessions[i, , drop = FALSE])
    processSession(session)
}
