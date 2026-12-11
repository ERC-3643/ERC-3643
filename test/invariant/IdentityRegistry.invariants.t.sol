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

import { StdInvariant } from "@forge-std/StdInvariant.sol";
import { console } from "@forge-std/console.sol";
import { IIdentity } from "@onchain-id/solidity/contracts/interface/IIdentity.sol";

import { IdentityRegistryProxy } from "contracts/proxy/IdentityRegistryProxy.sol";
import { IdentityRegistry } from "contracts/registry/implementation/IdentityRegistry.sol";

import { TREXSuiteTest } from "test/integration/helpers/TREXSuiteTest.sol";
import { IdentityRegistryHandler } from "test/invariant/handlers/IdentityRegistryHandler.sol";

/// @title IdentityRegistryInvariants
/// @notice Checks that two identity registries sharing one storage always read the same data, the last written by
///  either of them, after any sequence of registrations, updates and deletions.
/// @dev How an invariant test runs: Forge calls the functions of the handler in random order with random arguments
///  (256 runs of 64 calls, see foundry.toml) and, after each call, checks every `invariant_` function below. The
///  handler keeps a "ghost" copy of what the state should be, which the invariants compare with the contracts.
///
///  Starts from the suite of {TREXSuiteTest}, plus a second identity registry bound to the suite's storage, the way
///  two tokens of one issuer share their investors. The handler writes through either registry, for six wallets and
///  three identities.
///
///  Invariants:
///   INV-1  both registries and the storage return the identity and the country last written, by either registry
///   INV-2  contains(wallet) holds exactly when an identity is stored, in both registries
///   INV-3  an unregistered wallet is never verified, and keeps no country
///   INV-4  the storage stays bound to both registries, each of them its agent
contract IdentityRegistryInvariants is StdInvariant, TREXSuiteTest {

    IdentityRegistryHandler internal handler;

    /// @dev A second registry on the suite's storage, with `tokenAgent` as its agent.
    IdentityRegistry internal secondRegistry;

    function setUp() public override {
        super.setUp();
        secondRegistry = _deploySecondRegistryOnTheSuiteStorage();
        handler = _deployHandler();
        _targetTheHandler();
    }

    /// INV-1
    function invariant_everyReadReturnsTheLastWrite() public view {
        for (uint256 walletIndex = 0; walletIndex < handler.walletCount(); ++walletIndex) {
            address wallet = handler.walletAt(walletIndex);
            address expectedIdentity = address(handler.ghostIdentity(wallet));
            uint16 expectedCountry = handler.ghostCountry(wallet);
            assertEq(address(identityRegistryStorage.storedIdentity(wallet)), expectedIdentity, "INV-1 stored id");
            assertEq(identityRegistryStorage.storedInvestorCountry(wallet), expectedCountry, "INV-1 stored country");
            for (uint256 registryIndex = 0; registryIndex < handler.registryCount(); ++registryIndex) {
                IdentityRegistry registry = handler.registryAt(registryIndex);
                assertEq(address(registry.identity(wallet)), expectedIdentity, "INV-1 identity");
                assertEq(registry.investorCountry(wallet), expectedCountry, "INV-1 country");
            }
        }
    }

    /// INV-2
    function invariant_containsMeansAnIdentityIsStored() public view {
        for (uint256 walletIndex = 0; walletIndex < handler.walletCount(); ++walletIndex) {
            address wallet = handler.walletAt(walletIndex);
            bool stored = address(identityRegistryStorage.storedIdentity(wallet)) != address(0);
            for (uint256 registryIndex = 0; registryIndex < handler.registryCount(); ++registryIndex) {
                assertEq(
                    handler.registryAt(registryIndex).contains(wallet),
                    stored,
                    "INV-2 contains disagrees with the storage"
                );
            }
        }
    }

    /// INV-3
    function invariant_unregisteredWalletsAreNeverVerified() public view {
        for (uint256 walletIndex = 0; walletIndex < handler.walletCount(); ++walletIndex) {
            address wallet = handler.walletAt(walletIndex);
            if (identityRegistry.contains(wallet)) {
                continue;
            }
            assertEq(identityRegistry.investorCountry(wallet), 0, "INV-3 an unregistered wallet keeps a country");
            for (uint256 registryIndex = 0; registryIndex < handler.registryCount(); ++registryIndex) {
                assertFalse(
                    handler.registryAt(registryIndex).isVerified(wallet), "INV-3 an unregistered wallet is verified"
                );
            }
        }
    }

    /// INV-4
    function invariant_storageStaysBoundToBothRegistries() public view {
        address[] memory linked = identityRegistryStorage.linkedIdentityRegistries();
        assertEq(linked.length, 2, "INV-4 bound registries");
        assertEq(linked[0], address(identityRegistry), "INV-4 first registry");
        assertEq(linked[1], address(secondRegistry), "INV-4 second registry");
        assertTrue(identityRegistryStorage.isAgent(address(identityRegistry)), "INV-4 first registry agent");
        assertTrue(identityRegistryStorage.isAgent(address(secondRegistry)), "INV-4 second registry agent");
    }

    /// @notice How often each action ran, and how many writes succeeded (visible with `forge test -vv`).
    function invariant_callSummary() public view {
        console.log("registerIdentity ", handler.callsRegister());
        console.log("updateIdentity   ", handler.callsUpdateIdentity());
        console.log("updateCountry    ", handler.callsUpdateCountry());
        console.log("deleteIdentity   ", handler.callsDelete());
        console.log("successful writes", handler.successfulWrites());
    }

    // ----- Setup steps -----

    /// @dev Deploys a second identity registry behind a proxy, on the suite's registries and storage, binds it to the
    ///  storage and makes `tokenAgent` its agent.
    function _deploySecondRegistryOnTheSuiteStorage() private returns (IdentityRegistry registry) {
        vm.startPrank(deployer);
        registry = IdentityRegistry(
            address(
                new IdentityRegistryProxy(
                    address(trexImplementationAuthority),
                    address(trustedIssuersRegistry),
                    address(claimTopicsRegistry),
                    address(identityRegistryStorage)
                )
            )
        );
        identityRegistryStorage.bindIdentityRegistry(address(registry));
        registry.addAgent(tokenAgent);
        vm.stopPrank();
    }

    /// @dev Deploys the handler over both registries, with Alice, Bob, Charlie and three new wallets, and the
    ///  identities of Alice, Bob and Charlie.
    function _deployHandler() private returns (IdentityRegistryHandler newHandler) {
        IdentityRegistry[] memory registries = new IdentityRegistry[](2);
        registries[0] = identityRegistry;
        registries[1] = secondRegistry;
        address[] memory wallets = new address[](6);
        wallets[0] = aliceWallet;
        wallets[1] = bobWallet;
        wallets[2] = charlieWallet;
        for (uint256 i = 3; i < wallets.length; ++i) {
            wallets[i] = makeAddr(string.concat("wallet", vm.toString(i)));
        }
        IIdentity[] memory identities = new IIdentity[](3);
        identities[0] = aliceIdentity;
        identities[1] = bobIdentity;
        identities[2] = charlieIdentity;
        newHandler = new IdentityRegistryHandler(tokenAgent, registries, wallets, identities);
    }

    /// @dev Tells Forge to call only the handler's four actions.
    function _targetTheHandler() private {
        targetContract(address(handler));
        bytes4[] memory selectors = new bytes4[](4);
        selectors[0] = IdentityRegistryHandler.registerIdentity.selector;
        selectors[1] = IdentityRegistryHandler.updateIdentity.selector;
        selectors[2] = IdentityRegistryHandler.updateCountry.selector;
        selectors[3] = IdentityRegistryHandler.deleteIdentity.selector;
        targetSelector(FuzzSelector({ addr: address(handler), selectors: selectors }));
    }

}
