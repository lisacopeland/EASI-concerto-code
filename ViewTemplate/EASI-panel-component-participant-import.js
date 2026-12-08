testRunner.directive('ngFile', function () {
  return {
    restrict: 'A',
    scope: {
      ngModel: '=',
      ngChange: '&',
      type: '@',
    },
    link: function (scope, element, attrs) {
      if (scope.type && scope.type.toLowerCase() != 'file') {
        return;
      }
      element.bind('change', function () {
        let files = element[0].files;
        scope.ngModel = files;
        scope.$apply();
        scope.ngChange();
      });
    },
  };
});

testRunner.component('participantImport', {
  templateUrl: '/ViewTemplate/EASI-panel-component-participant-import/html',
  bindings: {},
  controller: function controller($scope, $location, participants, sessions, notif, transFilter) {
    $scope.messages = [];
    $scope.fileHeight = 1;
    $scope.vals = {};
    $scope.readProgress = 0;
    this.$onInit = function () {};

    $scope.goBack = function () {
      $location.path('/participants');
    };

    let onImportFinished = function (response) {
      $scope.messages = response.messages;
      angular.element("input[type='file']").val(null);
      $scope.$apply();

      if ($scope.messages.length === 0) {
        notif.toast(transFilter('panel_client_imported', { num: response.num }));
      } else {
        notif.toast(transFilter('panel_client_import_failed'));
      }
    };

    $scope.fileChanged = function () {
      $scope.messages = [];

      if ($scope.vals.file.length > 0) {
        const reader = new FileReader();

        reader.onload = function (evt) {
          const workbook = XLSX.read(evt.target.result, {
            type: 'array',
          });

          const worksheet = workbook.Sheets[workbook.SheetNames[0]];

          const rows = XLSX.utils.sheet_to_json(worksheet, {
            defval: '',
            raw: false,
            dateNF: 'yyyy-mm-dd',
          });

          console.log('Total rows:', rows.length);
          console.log('First row:', rows[0]);
          /*           let i = 0;

          while (i < rows.length) {
            const sessionId = rows[i]['Session Id'];
            const sessionRows = [];

            while (i < rows.length && rows[i]['Session Id'] === sessionId) {
              sessionRows.push(rows[i]);
              i++;
            }
            $scope.processRows(sessionRows);
          } */
          const sessions = new Map();

          rows.forEach((row) => {
            const sessionId = row['Session Id'];

            if (!sessions.has(sessionId)) {
              sessions.set(sessionId, []);
            }

            sessions.get(sessionId).push(row);
          });
          $scope.processRows(sessions);
        };
        reader.onprogress = function (evt) {
          if (evt.lengthComputable) {
            $scope.readProgress = Math.round((evt.loaded / evt.total) * 100);
            $scope.$applyAsync();
          }
        };
        reader.onerror = function () {
          console.error('Unable to read file', reader.error);
        };
        reader.readAsArrayBuffer($scope.vals.file[0]);
      }
    };

    $scope.processRows = function (sessions) {
      let completed = 0;

      for (const [sessionId, sessionRows] of sessions) {
        sessions.processSession({
          batchId: batchId,
          externalSessionId: sessionId,
          testCode: sessionRows[0]['Test Code'],
          rows: sessionRows,
        });

        completed++;

        console.log(`${completed} of ${sessions.size} uploaded`);
      }
    };
  },
});
