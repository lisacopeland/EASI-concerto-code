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
      { label: 'Initial', value: '0' },
      { label: 'All', value: '*' },
    ];

    this.$onInit = async function () {
      $scope.participant = this.participant;
      $scope.maxTestIteration = await sessions.fetchSessionMaxIteration($scope.participant.id);
      if ($scope.maxTestIteration > 0) {
        for (let i = 1; i <= $scope.maxTestIteration; i++) {
          $scope.testSessionIterations.push({ label: `Retest ${i}`, value: i });
        }
      }

      // now given that you have max test iteration, check whether you were routed here
      $scope.refreshSessions().then(() => {
              if ($routeParams.action) {
          $scope.selectedSessionFullId = $routeParams.action;
          $scope.refresh();
        }
      });
    };

    let getSession = function (fullId) {
      return $scope.sessions.find((session) => session.fullId === fullId);
    };

    $scope.getStatusLabel = function() {
      if ($scope.session === null) {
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
          $scope.selectedSessionFullId = null;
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
          console.log($scope.responses);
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
          $scope.$apply();
        });
    };
  },
});
