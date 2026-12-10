// Conventional Commits: el tipo siempre en ingles (feat, fix, docs, chore,
// test, refactor, ci), la descripcion en espanol.
export default {
    extends: ['@commitlint/config-conventional'],
    rules: {
        'body-max-line-length': [1, 'always', 120],
        'subject-case': [0],
    },
};
