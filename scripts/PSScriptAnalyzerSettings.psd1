@{
    # Rules whose findings are intended in scripts/repos.ps1 and scripts/homebuddy.ps1.
    # Every other rule fails the CI job.
    ExcludeRules = @(
        # The scripts print the same console lines as their bash twins.
        'PSAvoidUsingWriteHost'
        # The functions are internal helpers, not cmdlets: no -WhatIf, plural names where they
        # handle several items, and positional calls.
        'PSUseShouldProcessForStateChangingFunctions'
        'PSUseSingularNouns'
        'PSAvoidUsingPositionalParameters'
        # False positive on the redirection "2>$null" inside an if condition.
        'PSPossibleIncorrectUsageOfRedirectionOperator'
    )
}
