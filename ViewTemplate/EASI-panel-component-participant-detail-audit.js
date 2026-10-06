testRunner.component('participantDetailAudit', {
  templateUrl: '/ViewTemplate/EASI-panel-component-participant-detail-audit/html',
  bindings: {
    participant: '=',
  },
  controller: function controller($scope, sessions, scores, $routeParams) {
    $scope.participant = null;
    $scope.sessions = [];
    $scope.selectedTestIteration = 0;
    $scope.selectedSessionFullId = null;
    $scope.session = null;
    $scope.scores = [];
    $scope.responses = [];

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

    this.$onInit = function () {
      $scope.participant = this.participant;
      $scope.sessions.fetchSessionMaxIteration($scope.participant.id).then((result) => {
        $scope.maxTestIteration = result.maxTestIteration;
        if ($scope.maxTestIteration > 0) {
          for (let i = 1; i < $scope.maxTestIteration; i++) {
            $scope.testSessionIterations.push({ label: `Retest ${i}`, value: i });
          }
        }
      });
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

    // for populating the session selector
    $scope.refreshSessions = function () {
      return sessions
        .fetch({
          order: '-timeFinished',
          participantId: $scope.participant.id,
          testCode: '*',
          testIteration: $scope.selectedTestIteration, // for all sessions, 0 for initial, or a number
        })
        .then((response) => ($scope.sessions = response.collection));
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
