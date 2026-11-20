testRunner.component('itemReactivity', {
  templateUrl: '/ViewTemplate/EASI-test-component-item-reactivity/html',
  bindings: {
    item: '=',
    itemCount: '<',
  },
  controller: function controller($scope, transFilter) {
    $scope.language = testRunner.R.language;
    $scope.test = testRunner.R.test;
    $scope.items = testRunner.R.items;
    $scope.forms = {};    
    $scope.focused = false;
    $scope.settings = {};
    $scope.placeholderLeft = null;
    $scope.placeholderRight = null;
    $scope.inputType = 'HyperReactivity'; // can be 'HyperReactivity', ''HypoReactivity', 'Sensory Reactivity'
    $scope.reactivity = {
      left: undefined,
      right: undefined,
    };

    $scope.itemCount = 0; // TODO: Should this be the number of items or the number of stimItems?
    $scope.srItem = undefined;
    $scope.hypoItem = undefined;
    $scope.questionLabel = '';
    $scope.defaultHyperQuestionLabel = 'test_reactivity_hyper_label';
    $scope.defaultHypoQuestionLabel = 'test_reactivity_hypo_label';    

    let isValid = function () {
      const value = $scope.item?.value;
      if (value === undefined || value === null) {
        return false;
      }
      if ($scope.inputType === 'HyperReactivity') {
        const { strong, mild } = value;
        if (!Number.isFinite(strong) || !Number.isFinite(mild)) {
          return false;
        }
        const reactionTotal = strong + mild;
        return strong >= 0 && mild >= 0 && reactionTotal <= $scope.itemCount;
      }
      if ($scope.inputType === 'HypoReactivity') {
        const { possible } = value;
        if (!Number.isFinite(possible)) {
          return false;
        }
        return possible >= 0 && possible <= $scope.itemCount;
      } else {
        return true;
      }
    };

    let getQuestionLabel = function () {
      if ($scope.item.question === '') {
        return ($scope.inputType === 'HyperReactivity') ? transFilter($scope.defaultHyperQuestionLabel) : transFilter($scope.defaultHypoQuestionLabel);
      } else {
        return transFilter($scope.item.question);
      }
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

    // This is gonna handle the value from the SR Options Item
    $scope.handleSrItemChange = async function (changeResult) {
      // if itemvalue = 2 value is { strong: 1, mild: 0}
      // if itemValue = 1 value is { strong: 0, mild: 1}
      // if itemValue = 0 value is { strong: 0, mild: 0}
      switch (changeResult.itemValue) {
        case '2':
          $scope.item.value = { strong: 1, mild: 0 };
          break;
        case '1':
          $scope.item.value = { strong: 0, mild: 1 };
          break;
        case '0':
          $scope.item.value = { strong: 0, mild: 0 };
          break;
      }
    };

    $scope.handleHypoItemChange = async function (changeResult) {
      $scope.item.value = { possible: changeResult.itemValue };
    };

    this.$onInit = function () {
      $scope.itemCount = $scope.items.length;
      if ($scope.item === undefined) {
        $scope.item = this.item;
      }
      $scope.settings['max'] = $scope.itemCount;
      $scope.settings['min'] = 0;
      $scope.settings['step'] = 1;
      $scope.item.isValid = isValid;
      $scope.questionLabel = getQuestionLabel();
      let itemValue = undefined;
      $scope.inputType =
        $scope.item.trait === 'Tactile hyperreactivity' ? 'HyperReactivity' : 'HypoReactivity';
      if ($scope.test.code === 'SR' || $scope.test.code === 'PC') {
        // make a fake options item
        $scope.inputType = 'Sensory reactivity';
        if ($scope.item.value !== undefined) {
          const jsonValue = JSON.parse($scope.item.value);
          const { strong, mild } = jsonValue;
          if (strong === '1') {
            itemValue = '2';
          } else if (mild === '1') {
            itemValue = '1';
          } else {
            itemValue = '0';
          }
        }
        $scope.srItem = {
          id: $scope.item.id,
          enabled: $scope.item.enabled,
          type: 'options',
          trait: $scope.item.trait,
          question: getQuestionLabel(),
          question_trans: getQuestionLabel(),
          optionLabel1: 'Strong',
          optionValue1: '2',
          optionLabel2: 'Mild',
          optionValue2: '1',
          optionLabel3: 'None',
          optionValue3: '0',
          value: itemValue,
          skipped: 0,
          optionLabel1_trans: transFilter('Strong'),
          optionLabel2_trans: transFilter('Mild'),
          optionLabel3_trans: transFilter('None'),
          skipReason: '',
          required: true,
          suggestDiscontinue: false,
          canDiscontinue: 0,
        };
      } else if ($scope.inputType === 'HyperReactivity') {
        try {
          const values = JSON.parse($scope.item.value);

          $scope.reactivity.left = parseFloat(values.strong);
          $scope.reactivity.right = parseFloat(values.mild);

          $scope.item.value = {
            strong: $scope.reactivity.left,
            mild: $scope.reactivity.right,
          };
        } catch (ex) {
          $scope.item.value = undefined;
        }

        $scope.placeholderLeft = getPlaceholderLeft($scope.item);
        $scope.placeholderRight = getPlaceholderRight($scope.item);
      } else if ($scope.inputType === 'HypoReactivity') {
        try {
          const value = JSON.parse($scope.item.value);

          const { possible } = value;
          itemValue = parseFloat(possible);
          $scope.item.value = {
            possible: itemValue
            };
        } catch (ex) {
          $scope.item.value = undefined;
        }
        $scope.settings.inputType = 'number';
        $scope.settings.placeholder = transFilter('test_reactivity_hypo_placeholder');
        $scope.hypoItem = {
          id: $scope.item.id,
          enabled: $scope.item.enabled,
          type: 'open',
          trait: $scope.item.trait,
          question: getQuestionLabel(),
          question_trans: getQuestionLabel(),
          extraSettings: JSON.stringify($scope.settings),
          value: itemValue,
          skipped: 0,
          skipReason: '',
          required: true,
          suggestDiscontinue: false,
          canDiscontinue: 0,
        };
      } else {
        console.log('I dont know what inputtype this is ');
      }
    };

    $scope.onFocus = function () {
      $scope.focused = true;
    };

    $scope.onBlur = function () {
      $scope.focused = false;
    };

    $scope.validateHyperreactivityTotal = function () {
      const form = $scope.forms.hyperreactivityForm;

      if (!Number.isFinite($scope.reactivity.left) || !Number.isFinite($scope.reactivity.right)) {
        return;
      }
      const total = ($scope.reactivity.left ?? 0) + ($scope.reactivity.right ?? 0);
      const valid = total <= $scope.itemCount;

      if (valid === false) {
        form.right.$setValidity('totalExceeded', valid);
        form.left.$setValidity('totalExceeded', valid);
      } else {
        $scope.item.value = { strong: $scope.reactivity.left, mild: $scope.reactivity.right };
      }
    };
  },
});
