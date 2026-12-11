// SPDX-License-Identifier: GPL-3.0
//
//                                             :+#####%%%%%%%%%%%%%%+
//                                         .-*@@@%+.:+%@@@@@%%#***%@@%=
//                                     :=*%@@@#=.      :#@@%       *@@@%=
//                       .-+*%@%*-.:+%@@@@@@+.     -*+:  .=#.       :%@@@%-
//                   :=*@@@@%%@@@@@@@@@%@@@-   .=#@@@%@%=             =@@@@#.
//             -=+#%@@%#*=:.  :%@@@@%.   -*@@#*@@@@@@@#=:-              *@@@@+
//            =@@%=:.     :=:   *@@@@@%#-   =%*%@@@@#+-.        =+       :%@@@%-
//           -@@%.     .+@@@     =+=-.         @@#-           +@@@%-       =@@@@%:
//          :@@@.    .+@@#%:                   :    .=*=-::.-%@@@+*@@=       +@@@@#.
//          %@@:    +@%%*                         =%@@@@@@@@@@@#.  .*@%-       +@@@@*.
//         #@@=                                .+@@@@%:=*@@@@@-      :%@%:      .*@@@@+
//        *@@*                                +@@@#-@@%-:%@@*          +@@#.      :%@@@@-
//       -@@%           .:-=++*##%%%@@@@@@@@@@@@*. :@+.@@@%:            .#@@+       =@@@@#:
//      .@@@*-+*#%%%@@@@@@@@@@@@@@@@%%#**@@%@@@.   *@=*@@#                :#@%=      .#@@@@#-
//      -%@@@@@@@@@@@@@@@*+==-:-@@@=    *@# .#@*-=*@@@@%=                 -%@@@*       =@@@@@%-
//         -+%@@@#.   %@%%=   -@@:+@: -@@*    *@@*-::                   -%@@%=.         .*@@@@@#
//            *@@@*  +@* *@@##@@-  #@*@@+    -@@=          .         :+@@@#:           .-+@@@%+-
//             +@@@%*@@:..=@@@@*   .@@@*   .#@#.       .=+-       .=%@@@*.         :+#@@@@*=:
//              =@@@@%@@@@@@@@@@@@@@@@@@@@@@%-      :+#*.       :*@@@%=.       .=#@@@@%+:
//               .%@@=                 .....    .=#@@+.       .#@@@*:       -*%@@@@%+.
//                 +@@#+===---:::...         .=%@@*-         +@@@+.      -*@@@@@%+.
//                  -@@@@@@@@@@@@@@@@@@@@@@%@@@@=          -@@@+      -#@@@@@#=.
//                    ..:::---===+++***###%%%@@@#-       .#@@+     -*@@@@@#=.
//                                           @@@@@@+.   +@@*.   .+@@@@@%=.
//                                          -@@@@@=   =@@%:   -#@@@@%+.
//                                          +@@@@@. =@@@=  .+@@@@@*:
//                                          #@@@@#:%@@#. :*@@@@#-
//                                          @@@@@%@@@= :#@@@@+.
//                                         :@@@@@@@#.:#@@@%-
//                                         +@@@@@@-.*@@@*:
//                                         #@@@@#.=@@@+.
//                                         @@@@+-%@%=
//                                        :@@@#%@%=
//                                        +@@@@%-
//                                        :#%%=
//

pragma solidity 0.8.17;

import { StdStorage, Test, stdStorage } from "@forge-std/Test.sol";

import { Token } from "contracts/token/Token.sol";

/// @title TokenInitTest
/// @notice Tests the argument checks of Token.init.
/// @dev The tests call `init` directly on a Token deployed without proxy. Behind a TokenProxy, the proxy constructor
///  runs the same checks before it calls `init`, so these checks of `init` can only be reached this way. A successful
///  `init` runs in every suite deployment of the integration tests.
contract TokenInitTest is Test {

    using stdStorage for StdStorage;

    string internal constant NAME = "Token";
    string internal constant SYMBOL = "TKN";
    uint8 internal constant DECIMALS = 0;

    /// @dev The highest number of decimals Token.init accepts.
    uint8 internal constant MAX_DECIMALS = 18;

    /// @dev A token may start without an ONCHAINID identity and get one later.
    address internal constant NO_ONCHAINID = address(0);

    /// @dev Any non-zero addresses: every test stops before the token calls them.
    address internal identityRegistry = makeAddr("identityRegistry");
    address internal compliance = makeAddr("compliance");

    /// @dev A Token deployed without proxy and not initialized.
    Token internal implementation;

    function setUp() public {
        implementation = new Token();
    }

    // ----- init -----

    function test_init_RevertWhen_TheIdentityRegistryIsTheZeroAddress() public {
        vm.expectRevert(bytes("invalid argument - zero address"));
        implementation.init(address(0), compliance, NAME, SYMBOL, DECIMALS, NO_ONCHAINID);
    }

    function test_init_RevertWhen_TheComplianceIsTheZeroAddress() public {
        vm.expectRevert(bytes("invalid argument - zero address"));
        implementation.init(identityRegistry, address(0), NAME, SYMBOL, DECIMALS, NO_ONCHAINID);
    }

    function test_init_RevertWhen_TheNameIsEmpty() public {
        vm.expectRevert(bytes("invalid argument - empty string"));
        implementation.init(identityRegistry, compliance, "", SYMBOL, DECIMALS, NO_ONCHAINID);
    }

    function test_init_RevertWhen_TheSymbolIsEmpty() public {
        vm.expectRevert(bytes("invalid argument - empty string"));
        implementation.init(identityRegistry, compliance, NAME, "", DECIMALS, NO_ONCHAINID);
    }

    function test_init_RevertWhen_DecimalsAreAboveEighteen() public {
        vm.expectRevert(bytes("decimals between 0 and 18"));
        implementation.init(identityRegistry, compliance, NAME, SYMBOL, MAX_DECIMALS + 1, NO_ONCHAINID);
    }

    /// @dev Older TokenProxy versions could lose the "initialized" flag, which would let `init` run a second time.
    ///  `init` therefore also refuses a token that already has an owner. No current deployment reaches that state, so
    ///  the test writes an owner into storage while the flag stays clear.
    function test_init_RevertWhen_TheTokenAlreadyHasAnOwner() public {
        address legacyOwner = makeAddr("legacyOwner");
        stdstore.target(address(implementation)).sig(implementation.owner.selector).checked_write(legacyOwner);

        vm.expectRevert(bytes("already initialized"));
        implementation.init(identityRegistry, compliance, NAME, SYMBOL, DECIMALS, NO_ONCHAINID);
    }

}
