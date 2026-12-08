testRunner.service('sessions', function (api, $rootScope, $mdDialog, $location, auth) {
  this.broadcastCollectionChanged = function () {
    $rootScope.$broadcast('sessions:collectionChanged');
  };

  this.fetch = function (query = {}) {
    return api.action('fetchSessions', query, false);
  };

  this.fetchSessionMaxIteration = function (participant_id) {
    return api.action('fetchSessionMaxIteration', { participant_id: participant_id }, false);
  };

  this.fetchTestSessions = function (query = {}) {
    return api.action('fetchTestSessions', query, false);
  };

  this.fetchResponses = function (query = {}) {
    return api.action('fetchSessionResponses', query, false);
  };

  this.processSessions = function (session) {
    return api.action('processSessionRows', { session: session }, false);
  };

  this.delete = function (sessions) {
    let ids = {};
    if (!Array.isArray(sessions)) {
      ids[sessions.testCode] = [sessions.id];
    } else {
      for (let i = 0; i < sessions.length; i++) {
        let session = sessions[i];
        if (!ids[session.testCode]) ids[session.testCode] = [];
        ids[session.testCode].push(sessions[i].id);
      }
    }
    return api.action('deleteSessions', { ids: ids }).then((response) => {
      this.broadcastCollectionChanged();
      return response;
    });
  };

  this.addDialog = function (sessionAddObject) {
    let service = this;
    console.log('sessionAddObject ', sessionAddObject);
    return new Promise((resolve, reject) => {
      $mdDialog
        .show({
          controller: DialogSessionAddController,
          resolve: {
            sessionAddObject: () => {
              return sessionAddObject;
            },
          },
          templateUrl: '/ViewTemplate/EASI-panel-dialog-session-add/html',
          parent: angular.element(document.body),
          clickOutsideToClose: true,
        })
        .then((session) => {
          resolve(service.add(session));
        });
    });
  };

  this.add = function (session) {
    console.log('hi from the sessionService Add - ', session);
    return api
      .action('addSession', {
        session: session,
      })
      .then((response) => {
        this.broadcastCollectionChanged();
        return response.session;
      });
  };

  this.getLink = function (session) {
    return `${$location.protocol()}://${$location.host()}/test/start?tid=${session.testId}&sid=${session.id}&st=${session.token}&aid=${auth.user.id}`;
  };

  this.copyLink = function (session) {
    navigator.clipboard.writeText(this.getLink());
  };

  this.email = function (session) {
    return api.action('emailSession', {
      session: session,
    });
  };
});
