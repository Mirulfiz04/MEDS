// Page objects: every selector the flows use, one object per screen.
// Loaded with `- runScript: ../elements/pages.js`; used as ${output.page.<screen>.<name>}.
// Selectors are regular expressions matched against the whole label, so '?' is escaped.
output.page = {
  login: {
    // Hint text only: gone once the field has a value (switch to ids when the app adds them).
    email: 'Email',
    password: 'Password',
    submit: 'Login',
    createAccount: 'Create New Account',
    errorEmail: 'Enter a valid email',
    errorPassword: 'Enter your password',
  },
  register: {
    submit: 'Create Account',
    errorName: 'Enter your name',
    errorEmail: 'Enter a valid email',
    errorPassword: 'At least 6 characters',
    errorConfirm: 'Confirm your password',
  },
  nav: {
    home: 'Home',
    history: 'History',
    insights: 'Insights',
    profile: 'Profile',
  },
  home: {
    startSession: 'Start New Session',
    // Home merges its status card into one label.
    status: 'Current Status.*',
  },
  readiness: {
    title: 'Session options',
    heartRateSwitch: 'Heart-rate sensor',
    start: 'Start Session',
    startAnyway: 'Start anyway',
  },
  live: {
    cameraOnly: 'Camera-only mode',
    stop: 'Stop Session',
    endTitle: 'End Monitoring Session\\?',
    endConfirm: 'End Session',
  },
  history: {
    content: 'Search session or date|No monitoring sessions found',
    empty: 'No monitoring sessions found',
  },
  insights: {
    subtitle: 'Your emotion & heart-rate analytics',
  },
  profile: {
    privacy: 'Privacy & Security',
    logout: 'Log Out',
    logoutTitle: 'Log out\\?',
    logoutQuestion: 'Are you sure you want to log out\\?',
  },
  privacy: {
    deleteHistory: 'Delete session history',
    deleteTitle: 'Delete session history\\?',
    deleteConfirm: 'Delete',
  },
};
