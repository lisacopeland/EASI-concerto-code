const scoreOrder = {
  'Z Score': 0,
  Percentile: 1,
  'Raw Score': 2,
  Measure: 3,
};
testRunner.component('scoresFieldset', {
  templateUrl: '/ViewTemplate/EASI-panel-score-fieldset/html',
  bindings: {
    scoreObject: '=',
  },
  controller: function controller($scope, sessions, scores, $window, auth, $timeout) {
    $scope.isHalfCompleted = true;
    $scope.partialCompleted = false;
    $scope.scoreObject;
    this.$onInit = function () {
      $scope.scoreObject = this.scoreObject;
      if ($scope.scoreObject.itemsCompleted !== undefined && $scope.scoreObject.itemsCompleted !== null) {
        $scope.partialCompleted =
          $scope.scoreObject.itemsCompleted < $scope.scoreObject.scorableStimItems;
        $scope.isAtLeastHalfCompleted();          
      }

    };

    $scope.isAtLeastHalfCompleted = function (testCode) {
      if (
        $scope.scoreObject.itemsCompleted == null ||
        $scope.scoreObject.scorableStimItems == null
      ) {
        return true;
      }

      const completed = Number($scope.scoreObject.itemsCompleted);
      const total = Number($scope.scoreObject.scorableStimItems);

      if (!Number.isFinite(completed) || !Number.isFinite(total) || total <= 0) {
        return false;
      }

      $scope.isHalfCompleted = completed >= Math.ceil(total / 2);
    };
  },
});
