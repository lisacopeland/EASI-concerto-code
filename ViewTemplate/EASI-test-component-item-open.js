testRunner.component('itemOpen', {
  templateUrl: '/ViewTemplate/EASI-test-component-item-open/html',
  bindings: {
    item: '=',
    onChange: '&',
  },
  controller: function controller($scope, transFilter) {
    
    $scope.language = testRunner.R.language;
    $scope.focused = false;
    $scope.settings = {};
    $scope.defaultSkipLabel = transFilter('skip');
    $scope.skipLabel = null;
    $scope.placeholder = null;
    $scope.minValueMessage = null;
    $scope.maxValueMessage = null;
    $scope.lastValue = undefined;
    const ctrl = this;

    let getSkipLabel = function (item) {
      return $scope.settings['skipLabel_' + $scope.language]
        ? $scope.settings['skipLabel_' + $scope.language]
        : $scope.settings.skipLabel
          ? $scope.settings.skipLabel
          : $scope.defaultSkipLabel;
    };

    let getPlaceholder = function (item) {
      return $scope.settings['placeholder_' + $scope.language]
        ? $scope.settings['placeholder_' + $scope.language]
        : $scope.settings.placeholder;
    };

    let isValid = function
     () {
      return ($scope.item.value !== undefined && $scope.item.value !== null) || $scope.item.skipped;
    };

    this.$onInit = function () {
      $scope.item = this.item;
      if (this.item.extraSettings) $scope.settings = JSON.parse(this.item.extraSettings);
      if ($scope.settings.inputType == 'number') {
        this.item.value = parseFloat(this.item.value);
        if (isNaN(this.item.value)) this.item.value = undefined;
      }
      $scope.lastValue = this.item.value;

      $scope.item.isValid = isValid;
      $scope.skipLabel = getSkipLabel($scope.item);
      $scope.placeholder = getPlaceholder($scope.item);
    };

    $scope.selectOption = async function () {
      if (ctrl.item.value === $scope.lastValue) {
        return;
      }
      if (isValid) {
        $scope.lastValue = ctrl.item.value;
        const result = await ctrl.onChange({
          changeResult: {
            itemId: ctrl.item.id,
            itemValue: ctrl.item.value,
          },
        });
      }
    };

    $scope.onFocus = function () {
      $scope.focused = true;
    };

    $scope.onBlur = function () {
    
      $scope.focused = false;
      $scope.selectOption();
    };
    
    $scope.onKeyDown = function ($event) {
      if ($event.key === 'Enter') {
        $event.preventDefault();
        $scope.selectOption();
      }
    };

    $scope.onSkipChanged = function () {
      if ($scope.item.skipped) {
        $scope.item.value = null;
      }
    };
  },
});
