testRunner.component('itemReactivity', {
  templateUrl: '/ViewTemplate/EASI-test-component-item-reactivity/html',
  bindings: {
    item: '=',
    itemCount: '<',
  },
  controller: function controller($scope, transFilter) {
    $scope.language = testRunner.R.language;
    $scope.focused = false;
    $scope.settings = {};
    $scope.defaultSkipLabel = transFilter('skip');
    $scope.skipLabel = null;
    $scope.placeholderLeft = null;
    $scope.placeholderRight = null;
    $scope.itemCount = 0;
    $scope.questionLabel = '';
    $scope.defaultQuestionLabel = 'test_reactivity_input_label';

let isValid = function () {
  const value = $scope.item?.value;

  if (value === undefined || value === null) {
    return false;
  }

  const { strong, mild } = value;

  if (!Number.isFinite(strong) || !Number.isFinite(mild)) {
    return false;
  }

  const reactionTotal = strong + mild;

  return (
    strong >= 0 &&
    mild >= 0 &&
    reactionTotal <= $scope.itemCount
  );
};

    let getQuestionLabel = function () {
      if ($scope.item.question === '') {
            return  transFilter($scope.defaultQuestionLabel);
      } else {
        return transFilter($scope.item.question);
      }
      

    };
        
    let getSkipLabel = function (item) {
      return $scope.settings['skipLabel_' + $scope.language]
        ? $scope.settings['skipLabel_' + $scope.language]
        : $scope.settings.skipLabel
          ? $scope.settings.skipLabel
          : $scope.defaultSkipLabel;
    };

    let getPlaceholderLeft = function (item) {
      return $scope.settings['placeholderLeft_' + $scope.language]
        ? $scope.settings['placeholderLeft_' + $scope.language]
        : transFilter('test_reactivity_label_strong');
    };

    let getPlaceholderRight = function (item) {
      return $scope.settings['placeholderRight_' + $scope.language]
        ? $scope.settings['placeholderRight_' + $scope.language]
        : transFilter('test_reactivity_label_mild');
    };

    this.$onInit = function () {
      $scope.itemCount = this.itemCount;
      if ($scope.item === undefined) {
        $scope.item = this.item;
      }
      
      console.log('itemCount = ', $scope.itemCount);
      if (this.item.extraSettings) $scope.settings = JSON.parse(this.item.extraSettings);
      $scope.settings['max'] = $scope.itemCount;
      $scope.settings['min'] = 0;
      $scope.settings['step'] = 1;
      try {
        const values = JSON.parse(this.item.value);
        $scope.left = parseFloat(values['strong']);
        $scope.right = parseFloat(values['mild']);
        $scope.item.value = { strong: $scope.left, mild: $scope.right };
        console.log($scope.item.value);
      } catch (ex) {
        this.item.value = undefined;
        $scope.left = undefined;
        $scope.right = undefined;
      }

      $scope.item.isValid = isValid;
      $scope.questionLabel = getQuestionLabel();
      $scope.skipLabel = getSkipLabel($scope.item);
      $scope.placeholderLeft = getPlaceholderLeft($scope.item);
      $scope.placeholderRight = getPlaceholderRight($scope.item);
    };

    $scope.onFocus = function () {
      $scope.focused = true;
    };

    $scope.onBlur = function () {
      $scope.focused = false;
    };

    $scope.validateTotal = function () {
    console.log('validateTotal', {
  left: $scope.left,
  right: $scope.right,
  itemCount: $scope.itemCount,
  leftType: typeof $scope.left,
  rightType: typeof $scope.right
});
  if (!Number.isFinite($scope.left) || !Number.isFinite($scope.right)) {
    return; 
  }
  const total = ($scope.left ?? 0) + ($scope.right ?? 0);
  const valid = total <= $scope.itemCount;

      if (valid === false) {
        $scope.reactivityForm.right.$setValidity('totalExceeded', valid);
        $scope.reactivityForm.left.$setValidity('totalExceeded', valid);
      } else {
        $scope.item.value = { strong: $scope.left, mild: $scope.right };
      }
    };

    $scope.onSkipChanged = function () {
      if ($scope.item.skipped) {
        $scope.item.value = null;
        $scope.left = null;
        $scope.right = null;
      }
    };
  },
});
