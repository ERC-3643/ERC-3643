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
import { IClaimIssuer } from "@onchain-id/solidity/contracts/interface/IClaimIssuer.sol";

import { TREXSuiteTest } from "test/integration/helpers/TREXSuiteTest.sol";
import { TrustedIssuersRegistryHandler } from "test/invariant/handlers/TrustedIssuersRegistryHandler.sol";

/// @title TrustedIssuersRegistryInvariants
/// @notice Checks that the two views the registry keeps of the same relation stay in agreement after any sequence of
///  additions, updates and removals: the topics of each issuer, and the issuers of each topic.
/// @dev How an invariant test runs: Forge calls the functions of the handler in random order with random arguments
///  (256 runs of 64 calls, see foundry.toml) and, after each call, checks every `invariant_` function below. The
///  handler keeps a "ghost" copy of what the state should be, which the invariants compare with the contract.
///
///  Starts from the suite of {TREXSuiteTest}. The handler works with the suite's ClaimIssuer and five more issuers,
///  over six small topic numbers and the suite's CLAIM_TOPIC, so that the same topic often comes up for several
///  issuers.
///
///  Invariants:
///   INV-1  getTrustedIssuerClaimTopics(issuer) is the list the issuer was last given, and nothing once removed
///   INV-2  for every issuer and topic, the issuer appears under the topic as many times as the topic appears in the
///          issuer's list (duplicates included), and hasClaimTopic agrees
///   INV-3  getTrustedIssuers lists every trusted issuer once and nothing else, at most 50 of them
///   INV-4  a trusted issuer has between 1 and 15 topics
contract TrustedIssuersRegistryInvariants is StdInvariant, TREXSuiteTest {

    /// @dev The handler draws topics from 0 to 5, and CLAIM_TOPIC.
    uint256 internal constant SMALL_TOPICS = 6;

    /// @dev The registry trusts at most 50 issuers, each for at most 15 topics.
    uint256 internal constant MAX_TRUSTED_ISSUERS = 50;
    uint256 internal constant MAX_TOPICS_PER_ISSUER = 15;

    TrustedIssuersRegistryHandler internal handler;

    function setUp() public override {
        super.setUp();

        IClaimIssuer[] memory issuers = new IClaimIssuer[](6);
        issuers[0] = claimIssuer;
        for (uint256 i = 1; i < issuers.length; ++i) {
            issuers[i] = IClaimIssuer(makeAddr(string.concat("issuer", vm.toString(i))));
        }
        uint256[] memory topics = new uint256[](SMALL_TOPICS + 1);
        for (uint256 topic = 0; topic < SMALL_TOPICS; ++topic) {
            topics[topic] = topic;
        }
        topics[SMALL_TOPICS] = CLAIM_TOPIC;
        handler = new TrustedIssuersRegistryHandler(trustedIssuersRegistry, deployer, issuers, topics);

        targetContract(address(handler));
        bytes4[] memory selectors = new bytes4[](3);
        selectors[0] = TrustedIssuersRegistryHandler.addTrustedIssuer.selector;
        selectors[1] = TrustedIssuersRegistryHandler.updateIssuerClaimTopics.selector;
        selectors[2] = TrustedIssuersRegistryHandler.removeTrustedIssuer.selector;
        targetSelector(FuzzSelector({ addr: address(handler), selectors: selectors }));
    }

    /// INV-1
    function invariant_issuerTopicsAreTheLastListGiven() public view {
        for (uint256 i = 0; i < handler.issuerCount(); ++i) {
            IClaimIssuer issuer = handler.issuerAt(i);
            uint256[] memory expected = handler.ghostTopicsOf(issuer);
            assertEq(trustedIssuersRegistry.isTrustedIssuer(address(issuer)), expected.length > 0, "INV-1 trusted");
            if (expected.length > 0) {
                assertEq(trustedIssuersRegistry.getTrustedIssuerClaimTopics(issuer), expected, "INV-1 topics");
            }
        }
    }

    /// INV-2
    function invariant_bothViewsDescribeTheSameRelation() public view {
        for (uint256 topicIndex = 0; topicIndex < handler.topicCount(); ++topicIndex) {
            uint256 topic = handler.topicAt(topicIndex);
            IClaimIssuer[] memory listed = trustedIssuersRegistry.getTrustedIssuersForClaimTopic(topic);
            uint256 expectedTotal;
            for (uint256 i = 0; i < handler.issuerCount(); ++i) {
                IClaimIssuer issuer = handler.issuerAt(i);
                uint256 expected = _occurrences(handler.ghostTopicsOf(issuer), topic);
                expectedTotal += expected;
                assertEq(
                    _occurrences(listed, issuer), expected, "INV-2 topic -> issuers disagrees with issuer -> topics"
                );
                assertEq(
                    trustedIssuersRegistry.hasClaimTopic(address(issuer), topic), expected > 0, "INV-2 hasClaimTopic"
                );
            }
            assertEq(listed.length, expectedTotal, "INV-2 an unknown issuer is listed under a topic");
        }
    }

    /// INV-3
    function invariant_trustedIssuersAreListedOnce() public view {
        IClaimIssuer[] memory listed = trustedIssuersRegistry.getTrustedIssuers();
        uint256 trustedCount;
        for (uint256 i = 0; i < handler.issuerCount(); ++i) {
            IClaimIssuer issuer = handler.issuerAt(i);
            bool isTrusted = handler.ghostTopicsOf(issuer).length > 0;
            if (isTrusted) {
                ++trustedCount;
            }
            uint256 expectedOccurrences = isTrusted ? 1 : 0;
            assertEq(_occurrences(listed, issuer), expectedOccurrences, "INV-3 an issuer is listed other than once");
        }
        assertEq(listed.length, trustedCount, "INV-3 an unknown issuer is listed");
        assertLe(listed.length, MAX_TRUSTED_ISSUERS, "INV-3 more than 50 issuers");
    }

    /// INV-4
    function invariant_trustedIssuersHaveOneToFifteenTopics() public view {
        IClaimIssuer[] memory listed = trustedIssuersRegistry.getTrustedIssuers();
        for (uint256 i = 0; i < listed.length; ++i) {
            uint256 topicCount = trustedIssuersRegistry.getTrustedIssuerClaimTopics(listed[i]).length;
            assertGt(topicCount, 0, "INV-4 a trusted issuer without topic");
            assertLe(topicCount, MAX_TOPICS_PER_ISSUER, "INV-4 a trusted issuer with more than 15 topics");
        }
    }

    /// @notice How often each action ran and succeeded (visible with `forge test -vv`).
    function invariant_callSummary() public view {
        console.log("add    ", handler.callsAdd(), "succeeded", handler.successfulAdds());
        console.log("update ", handler.callsUpdate(), "succeeded", handler.successfulUpdates());
        console.log("remove ", handler.callsRemove(), "succeeded", handler.successfulRemoves());
    }

    // ----- Helpers -----

    /// @dev How many times `_value` is in `_values`.
    function _occurrences(uint256[] memory _values, uint256 _value) private pure returns (uint256 occurrences) {
        for (uint256 i = 0; i < _values.length; ++i) {
            if (_values[i] == _value) {
                ++occurrences;
            }
        }
    }

    /// @dev How many times `_value` is in `_values`.
    function _occurrences(IClaimIssuer[] memory _values, IClaimIssuer _value)
        private
        pure
        returns (uint256 occurrences)
    {
        for (uint256 i = 0; i < _values.length; ++i) {
            if (_values[i] == _value) {
                ++occurrences;
            }
        }
    }

}
