function DialogDiscontinueTestController($scope, $mdDialog, testDiscontinueReasons) {
  $scope.testDiscontinueReasons = testDiscontinueReasons;
  $scope.testDiscontinueReason = null;

  $scope.discontinue = function () {
    $mdDialog.hide({
      label: $scope.testDiscontinueReason.label,
      value: $scope.testDiscontinueReason.value
    });
  };
  
  $scope.cancel = function () {
    $mdDialog.cancel();
  };
}
