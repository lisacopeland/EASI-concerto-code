testRunner.component('itemReactivity', {
  templateUrl: '/ViewTemplate/EASI-test-component-item-reactivity/html',
  bindings: {
    item: '=',
  },
  controller: function controller($scope, transFilter) {
    $scope.language = testRunner.R.language;
    $scope.dictionary = testRunner.R.dictionary;
    $scope.options = [];
    $scope.focused = false;
    $scope.settings = {};
    $scope.sections = [];

    let isValid = function () {
      return ($scope.item.value !== undefined && $scope.item.value !== null) || $scope.item.skipped;
    };

    this.$onInit = function () {
      $scope.item = this.item;
      if (this.item.extraSettings) $scope.settings = JSON.parse(this.item.extraSettings);
      $scope.setOptions();

      $scope.item.isValid = isValid;
    };

    $scope.setOptions = function () {
      let optionLabel =
        $scope.item.value !== undefined && $scope.item.value.option !== undefined
          ? $scope.item.value.option
          : '';

      $scope.options = $scope.settings.options.map(function (option) {
        if (option.label === optionLabel) {
          return {
            value: option.value,
            label: option.label,
            criteria: option.criteria.map(function (criterion) {
              return {
                label: criterion,
                selected: $scope.item.value.criteria.includes(criterion),
              };
            }),
          };
        } else {
          return {
            value: option.value,
            label: option.label,
            criteria: option.criteria.map(function (criterion) {
              return {
                label: criterion,
                selected: false,
              };
            }),
          };
        }
      });
      console.log('scope.options: ', $scope.options);
    };

    // If value.option === option.label
    // do something
    // else
    // all criterion

    $scope.updateValue = function (criterionLabel) {
      $scope.item.value = {};
      let targetOptionLabel;
      // find the option that this criterion belongs too
      $scope.options.forEach((option) => {
        const targetCriterion = option.criteria.find((y) => y.label === criterionLabel);
        if (targetCriterion !== undefined) {
          targetOptionLabel = option.label;
          $scope.item.value = { option: option.label, criteria: [] };
          option.criteria.forEach((x) => {
            if (x.selected === true) {
              $scope.item.value.criteria.push(x);
            }
          });
        } else {
          option.criteria.forEach((x) => {
            x.selected = false;
          });
        }
      });
    };

    $scope.onFocus = function () {
      $scope.focused = true;
    };

    $scope.onBlur = function () {
      $scope.focused = false;
    };
  },
});
