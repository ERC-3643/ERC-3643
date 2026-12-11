# Contributing to T-REX Protocol

We love your input! We want to make contributing to this project as easy and transparent as possible, whether it's:

- Reporting a bug
- Discussing the current state of the code
- Submitting a fix
- Proposing new features

## We Develop with Github

We use Github to host code, to track issues and feature requests, as well as accept pull requests.

## We Use [Github Flow](https://guides.github.com/introduction/flow/index.html), So All Code Changes Happen Through Pull Requests

Pull requests are the best way to propose changes to the codebase. We actively welcome your pull requests:

1. Fork the repo and create your branch from `main`.
2. If you've added code that should be tested, add tests. Our test suite uses Foundry (Solidity).
3. Ensure the test suite passes. Tests are automated and any PR will trigger them automatically.
4. Make sure your code lints. We use Foundry's built-in linting (`forge lint`) and formatting (`forge fmt`) for Solidity code.
5. Issue that pull request!

## Any contributions you make will be under the GPL v3 Software License

In short, when you submit code changes, your submissions are understood to be under the same [GNU General Public License v3.0](http://www.gnu.org/licenses/gpl-3.0.html) that covers the project. Feel free to contact the maintainers if that's a concern.

## Report bugs using Github's [issues](https://github.com/ERC-3643/ERC-3643/issues)

We use GitHub issues to track public bugs. Report a bug by [opening a new issue](https://github.com/ERC-3643/ERC-3643/issues/new); it's that easy!

## Write bug reports with detail, background, and sample code

Great Bug Reports tend to have:

- A quick summary and/or background
- Steps to reproduce
    - Be specific!
    - Give sample code if you can.
- What you expected would happen
- What actually happens

## Use a Consistent Coding Style

We use Foundry's built-in linting and formatting tools for Solidity code. Linting is automatically enabled on build (`forge build`) and you can manually run `forge lint` to check your code. Tests are formatted with `forge fmt`; the contracts in `contracts/` keep the layout they were audited with and are left out of it. Make sure your code follows the style guide and passes all linting checks.

### Writing tests

Tests are read far more often than they are written, often by someone new to the protocol. Write them so that a junior developer can follow each one without help:

- Start each test contract with `@title`, `@notice` (what it tests) and `@dev` (the starting state, and anything the reader needs to know about the setup).
- Group tests in sections per function (`// ----- transfer -----`), the successful cases first, then the reverts.
- Name tests `test_<function>_<Outcome>`, `test_<function>_RevertWhen_<Condition>`, `testFuzz_<function>_<Property>` and `invariant_<property>`.
- Use full words for every name, and name every number that means something: a protocol limit (`MAX_MODULES`), an amount a test reuses (`AMOUNT`), a computed value (`shortfall`).
- In fuzz tests, keep the fuzzed parameter as it is and give its bounded value a name of its own: `uint256 amount = bound(_amount, 1, balance);`.
- Give every assertion a message that says what was expected.
- Put test-only contracts in `test/integration/mocks`, each with a header that says which check it lets the tests reach.

## Commit Messages

We use [Gitmoji](https://gitmoji.dev/) for commit messages: the emoji identifies the purpose of a
commit at a glance, in place of a `feat:` / `fix:` keyword.

```
<emoji> [scope?][:?] <message>
```

```
✅ (token): Cover a forced transfer that unfreezes tokens
🐛 (gateway): Reject usage authorization for an unregistered IRS
📝 Explain how the factory derives the suite addresses
```

Keep it to a single line, in an informal tone. Say what the change does, not which files it touches.

This is enforced by [commitlint](https://commitlint.js.org/) through the `commit-msg` git hook, using
the rules in `commitlint.config.js`. Run `npm install` once after cloning to activate the hooks —
that also installs the `pre-commit` hook running `forge fmt --check`. Set `HUSKY=0` to skip them.

## License

By contributing, you agree that your contributions will be licensed under its GPL v3 License.
