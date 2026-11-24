testRunner.component('participantDetailAudit', {
  templateUrl: '/ViewTemplate/EASI-panel-component-participant-detail-audit/html',
  bindings: {
    participant: '=',
  },
  controller: function controller($scope, sessions, scores, $routeParams, transFilter) {
    $scope.participant = null;
    $scope.sessions = [];
    $scope.selectedTestIteration = '0';
    $scope.selectedSessionFullId = null;
    $scope.session = null;
    $scope.scores = [];
    $scope.responses = [];
    $scope.initial = true;
    $scope.initialIteration = transFilter('panel_initial_session');
    $scope.allIterations = transFilter('panel_all_sessions');
    
    $scope.ongoingFetchesNum = 0;
    $scope.expandables = {
      responses: true,
      scores: true,
    };
    $scope.responsesQuery = {
      order: 'item_id',
    };
    $scope.maxTestIteration = 0;
    $scope.testSessionIterations = [
      { label: $scope.initialIteration, value: '0' },
      { label: $scope.allIterations, value: '*' },
    ];

    this.$onInit = async function () {
      $scope.participant = this.participant;
      $scope.maxTestIteration = await sessions.fetchSessionMaxIteration($scope.participant.id);
      if ($scope.maxTestIteration > 0) {
        for (let i = 1; i <= $scope.maxTestIteration; i++) {
          const iterationLabel = transFilter('panel_retest_session', { value: i }) 
          $scope.testSessionIterations.push({ label: iterationLabel, value: i });
          // $scope.testSessionIterations.push({ label: `Retest ${i}`, value: i });
        }
      }
      if ($routeParams.action) {
        const param = $routeParams.action;
        const lastDash = param.lastIndexOf('-');
        $scope.selectedSessionFullId = param.substring(0, lastDash);
        $scope.selectedTestIteration = param.substring(lastDash + 1);
        await $scope.refreshSessions();
        $scope.refresh();
      } else {
        $scope.selectedSessionFullId = null;
        $scope.refreshSessions();
      }

    };

    let getSession = function (fullId) {
      return $scope.sessions.find((session) => session.fullId === fullId);
    };

    $scope.getStatusLabel = function() {
      if ($scope.session === undefined || $scope.session === null) {
        return ""
      }
        if ($scope.session.status === 2) {
          return transFilter("Submitted")
        }
        else if ($scope.session.status === 1) {
          return transFilter("Discontinued")
        } else {
          return ""
        }
    }
    
    $scope.getSkippedLabel = function(skipped) {
      if (skipped) {
        return transFilter("Skipped")
      } else {
        return transFilter("Not Skipped")
      }
        
    }

    // for populating the session selector
    // TODO: status should be described better
    $scope.refreshSessions = function () {
          $scope.session = null;
          $scope.scores = [];
          $scope.responses = [];
          
          $scope.$applyAsync();
        
      return sessions
        .fetch({
          order: '-timeFinished',
          participantId: $scope.participant.id,
          testCode: '*',
          status: 'completed',
          testIteration: $scope.selectedTestIteration, // for all sessions, 0 for initial, or a number
        })
        .then((response) => {
          $scope.sessions = response.collection
          });
    };

    // Called when the user makes a selection from the testSession dropdown
    $scope.refresh = function () {
      $scope.session = getSession($scope.selectedSessionFullId);
      $scope.refreshAudit();
      $scope.refreshDetails();
    };

    // get the responses for the chosen session
    $scope.refreshAudit = function () {
      sessions
        .fetchResponses({
          testCode: $scope.session.testCode,
          sessionId: $scope.session.id,
        })
        .then((response) => {
          $scope.responses = response.collection;
          $scope.$apply();
        });
    };

    // get the scores for this chosen session
    $scope.refreshDetails = function () {
      scores
        .fetchSession({
          testCode: $scope.session.testCode,
          sessionId: $scope.session.id,
        })
        .then((response) => {
          $scope.scores = response.collection;
          $scope.scoreObjects = scores.buildScoresObjectArray(response.collection);
          
          
          
          $scope.$apply();
        });
    };
  },
});
