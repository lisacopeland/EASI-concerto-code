testRunner.component('itemOptions', {
  templateUrl: '/ViewTemplate/EASI-test-component-item-options/html',
  bindings: {
    item: '=',
    onChange: '&',
  },
  controller: function controller($scope, transFilter) {
    $scope.language = testRunner.R.language;
    $scope.dictionary = testRunner.R.dictionary;
    $scope.options = [];
    $scope.focused = false;
    $scope.settings = {};
    const ctrl = this;

    let setOptions = function (item) {
      for (let i = 1; i <= 5; i++) {
        let label = item['optionLabel' + i + '_trans'];
        let value = item['optionValue' + i];
        if (label) {
          $scope.options.push({
            label: label,
            value: value,
          });
        }
      }
    };

    // Used in the template to know if an option is disabled
    $scope.isOptionDisabled = function (option) {
      return ($scope.item.disabledOptions || []).includes(option.value);
    };

    let isValid = function () {
      return ($scope.item.value !== undefined && $scope.item.value !== null) || $scope.item.skipped;
    };

    let isKeyboardSelectionIndexBased = function () {
      return $scope.settings.indexBasedKeyboardSelection === true;
    };

    this.$onInit = function () {
      $scope.item = this.item;
      if (this.item.extraSettings) $scope.settings = JSON.parse(this.item.extraSettings);
      setOptions(this.item);
      $scope.item.isValid = isValid;
    };

    this.$onChanges = function (changes) {
      if (changes.item) {
        console.log('item changed');
        console.log('old:', changes.item.previousValue);
        console.log('new:', changes.item.currentValue);
      }
    };

    let isValidOption = function (value) {
      for (let i = 0; i < $scope.options.length; i++) {
        if ($scope.options[i].value == value) return true;
      }
      return false;
    };

    $scope.selectOption = async function (value, $event = null) {
      if ($event) {
        let elem = angular.element($event.currentTarget);
        if (!$scope.focused) elem.parent().parent().focus();
      }

      if (isValidOption(value)) {
        $scope.item.skipped = false;
        $scope.item.value = value;
        const result = await ctrl.onChange({
          changeResult: {
            itemId: ctrl.item.id,
            itemValue: ctrl.item.value,
          },
        });
        if (!result || !result.focusHandled) {
          $scope.focusNextElement();
        }
      }
    };

    $scope.focusNextElement = function () {
      const tabable = $('[tabindex=0]');
      if (tabable.length > 0) {
        const activeElement = $(document.activeElement);
        const activeIndex = tabable.index(activeElement);
        const nextIndex = (activeIndex + 1) % tabable.length;
        tabable.get(nextIndex).focus();
      }
    };

    $scope.onKeyPressed = function ($event) {
      if (isKeyboardSelectionIndexBased()) {
        let maxKeyCode = 48 + $scope.options.length;
        if ($event.keyCode >= 49 && $event.keyCode <= maxKeyCode) {
          const selection = $event.keyCode - 49;
          $scope.selectOption($scope.options[selection].value);
        }
      } else {
        const selection = $event.key;
        $scope.selectOption(selection);
      }
    };

    $scope.onFocus = function () {
      $scope.focused = true;
    };

    $scope.onBlur = function () {
      $scope.focused = false;
    };
  },
});
