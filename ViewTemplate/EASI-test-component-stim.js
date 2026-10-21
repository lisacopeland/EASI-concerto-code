testRunner.component('stimCard', {
  templateUrl: '/ViewTemplate/EASI-test-component-stim/html',
  bindings: {
    stimulus: '<',
    onChange: '&',
  },

  controller: function controller($scope, $mdDialog) {
    $scope.items = testRunner.R.items;
    $scope.test = testRunner.R.test;
    $scope.language = testRunner.R.language;
    $scope.dictionary = testRunner.R.dictionary;
    $scope.defaultdiscontinueLabel = $scope.dictionary.discontinue;
    $scope.discontinueLabel = null;
    $scope.discontinueReason = "Item exceeded the child's ability";
    $scope.displayDiscontinueMessage = false;
    $scope.isRequired = false;

    const ctrl = this;

    $scope.itemSkipReasons = $scope.test.itemSkipReasons
      ? JSON.parse($scope.test.itemSkipReasons)
      : [];

    $scope.testDiscontinueReasons = $scope.test.testDiscontinueReasons
      ? JSON.parse($scope.test.testDiscontinueReasons)
      : [];

    let getdiscontinueLabel = function () {
      return $scope.defaultdiscontinueLabel;
    };

    // you need to know if they are sequential
    $scope.handleChange = async function (changeResult) {
      return await ctrl.onChange({
        changeResult: {
          action: 'change',
          itemId: changeResult.itemId,
          itemValue: changeResult.itemValue,
        },
      });
    };

    $scope.handleDiscontinue = async function (reason) {
      return await ctrl.onChange({
        changeResult: {
          action: 'discontinue',
          itemId: ctrl.stimulus.items[0].id,
          reason: reason,
        },
      });
    };

    $scope.skipStimulus = function () {
      $scope.stimulus.stimulusSkipped = !$scope.stimulus.stimulusSkipped;
      for (let y = 0; y < $scope.stimulus.items.length; y++) {
        let item = $scope.stimulus.items[y];
        item.skipped = $scope.stimulus.stimulusSkipped;
        item.value = null;
        item.skipReason = null;
      }
      $scope.isRequired = $scope.stimulus.stimulusSkipped;
    };

    $scope.skipReasonChanged = function () {
      for (let y = 0; y < $scope.stimulus.items.length; y++) {
        let item = $scope.stimulus.items[y];
        item.skipped = true;
        item.skipReason = $scope.stimulus.stimulusSkipReason;
      }
    };

    $scope.openDiscontinueDialog = async function () {
      try {
        const reason = await $mdDialog.show({
          controller: DialogDiscontinueTestController,
          locals: {
            testDiscontinueReasons: $scope.testDiscontinueReasons,
          },

          templateUrl: '/ViewTemplate/EASI-test-discontinue-dialog/html',
          clickOutsideToClose: true,
        });
        console.log('reason was ', reason);
        $scope.handleDiscontinue(reason);
        // If the user presses discontinue - you need to either be done with section or the test
      } catch (error) {
        // User clicked Cancel
        console.log('not discontinuing');
      }
    };

    this.$onInit = function () {
      console.log('hi from oninit');
      $scope.discontinueLabel = getdiscontinueLabel($scope.item);
    };

    this.$onChanges = function () {
      $scope.stimulus = this.stimulus;
      console.log('stimulus changed:', $scope.stimulus);
      if ($scope.stimulus.discontinueMessage !== null) {
        $scope.displayDiscontinueMessage = true;
      }
    };
  },
});
