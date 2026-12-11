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

import { ModularCompliance } from "contracts/compliance/modular/ModularCompliance.sol";
import { ITREXFactory } from "contracts/factory/ITREXFactory.sol";
import { IdentityRegistry } from "contracts/registry/implementation/IdentityRegistry.sol";
import { IdentityRegistryStorage } from "contracts/registry/implementation/IdentityRegistryStorage.sol";
import { Token } from "contracts/token/Token.sol";

import { TREXSuiteTest } from "test/integration/helpers/TREXSuiteTest.sol";

/// @title TREXFactoryFuzzTest
/// @notice Checks that, whatever the salt and the agents, a deployment gives one complete suite, wired together, owned
///  by the token owner, and recorded under its salt.
/// @dev Each test takes random inputs from Forge and runs 2,000 times; `bound` maps a random input into the range the
///  property needs. Starts from the suite of {TREXSuiteTest}. `deployer` owns the factory.
contract TREXFactoryFuzzTest is TREXSuiteTest {

    /// @dev The factory accepts at most 5 agents of each kind, 5 claim topics and 5 trusted issuers.
    uint256 internal constant MAX_AGENTS = 5;
    uint256 internal constant MAX_CLAIM_TOPICS_OR_ISSUERS = 5;

    /// @dev Upper bound of the fuzzed list lengths over the limits: long enough to show any length is refused.
    uint256 internal constant MAX_FUZZED_LENGTH = 20;

    // ----- deployTREXSuite -----

    function testFuzz_deployTREXSuite_DeploysAWiredSuiteUnderTheSalt(string memory _salt) public {
        vm.assume(bytes(_salt).length > 0);

        Token deployedToken = _deploy(_salt, _tokenDetails(deployer, "Token name", "SYM"));

        IdentityRegistry registry = IdentityRegistry(address(deployedToken.identityRegistry()));
        IdentityRegistryStorage registryStorage = IdentityRegistryStorage(address(registry.identityStorage()));
        ModularCompliance compliance = ModularCompliance(address(deployedToken.compliance()));
        assertEq(deployedToken.owner(), deployer, "token owner");
        assertEq(registry.owner(), deployer, "identity registry owner");
        assertEq(compliance.owner(), deployer, "compliance owner");
        assertEq(compliance.getTokenBound(), address(deployedToken), "compliance bound to the token");
        assertTrue(registry.isAgent(address(deployedToken)), "the token is agent of its identity registry");
        assertEq(registryStorage.linkedIdentityRegistries()[0], address(registry), "registry bound to its storage");
        assertTrue(deployedToken.onchainID() != address(0), "the token received an ONCHAINID");
        assertTrue(deployedToken.paused(), "a new token starts paused");
    }

    function testFuzz_deployTREXSuite_GivesDistinctSaltsDistinctSuites(string memory _saltA, string memory _saltB)
        public
    {
        vm.assume(bytes(_saltA).length > 0 && bytes(_saltB).length > 0);
        vm.assume(keccak256(bytes(_saltA)) != keccak256(bytes(_saltB)));

        Token tokenA = _deploy(_saltA, _tokenDetails(deployer, "Token A", "TKA"));
        Token tokenB = _deploy(_saltB, _tokenDetails(deployer, "Token B", "TKB"));

        assertTrue(address(tokenA) != address(tokenB), "distinct tokens");
        assertTrue(address(tokenA.identityRegistry()) != address(tokenB.identityRegistry()), "distinct registries");
        assertTrue(address(tokenA.compliance()) != address(tokenB.compliance()), "distinct compliances");
    }

    function testFuzz_deployTREXSuite_AddsEveryConfiguredAgent(uint256 _irAgentCount, uint256 _tokenAgentCount) public {
        uint256 irAgentCount = bound(_irAgentCount, 0, MAX_AGENTS);
        uint256 tokenAgentCount = bound(_tokenAgentCount, 0, MAX_AGENTS);
        ITREXFactory.TokenDetails memory tokenDetails = _tokenDetails(deployer, "Token name", "SYM");
        tokenDetails.irAgents = _agents("irAgent", irAgentCount);
        tokenDetails.tokenAgents = _agents("tokenAgent", tokenAgentCount);

        Token deployedToken = _deploy("salt", tokenDetails);

        IdentityRegistry registry = IdentityRegistry(address(deployedToken.identityRegistry()));
        for (uint256 i = 0; i < irAgentCount; ++i) {
            assertTrue(registry.isAgent(tokenDetails.irAgents[i]), "identity registry agent");
        }
        for (uint256 i = 0; i < tokenAgentCount; ++i) {
            assertTrue(deployedToken.isAgent(tokenDetails.tokenAgents[i]), "token agent");
        }
    }

    function testFuzz_deployTREXSuite_RevertWhen_TheSaltWasAlreadyUsed(string memory _salt) public {
        vm.assume(bytes(_salt).length > 0);
        ITREXFactory.TokenDetails memory tokenDetails = _tokenDetails(deployer, "Token name", "SYM");
        ITREXFactory.ClaimDetails memory claimDetails = _noClaims();
        vm.startPrank(deployer);
        trexFactory.deployTREXSuite(_salt, tokenDetails, claimDetails);

        vm.expectRevert(bytes("token already deployed"));
        trexFactory.deployTREXSuite(_salt, tokenDetails, claimDetails);
        vm.stopPrank();
    }

    /// @dev `_onTheToken` picks the list that is too long: the token's agents, or else the identity registry's.
    function testFuzz_deployTREXSuite_RevertWhen_MoreThanFiveAgentsOfOneKind(uint256 _count, bool _onTheToken) public {
        uint256 count = bound(_count, MAX_AGENTS + 1, MAX_FUZZED_LENGTH);
        ITREXFactory.TokenDetails memory tokenDetails = _tokenDetails(deployer, "Token name", "SYM");
        if (_onTheToken) {
            tokenDetails.tokenAgents = _agents("tokenAgent", count);
        } else {
            tokenDetails.irAgents = _agents("irAgent", count);
        }
        ITREXFactory.ClaimDetails memory claimDetails = _noClaims();

        vm.prank(deployer);
        vm.expectRevert(bytes("max 5 agents at deployment"));
        trexFactory.deployTREXSuite("salt", tokenDetails, claimDetails);
    }

    /// @dev `_tooManyTopics` picks the list that is too long: the claim topics, or else the trusted issuers.
    function testFuzz_deployTREXSuite_RevertWhen_MoreThanFiveClaimTopicsOrIssuers(uint256 _count, bool _tooManyTopics)
        public
    {
        uint256 count = bound(_count, MAX_CLAIM_TOPICS_OR_ISSUERS + 1, MAX_FUZZED_LENGTH);
        ITREXFactory.TokenDetails memory tokenDetails = _tokenDetails(deployer, "Token name", "SYM");
        ITREXFactory.ClaimDetails memory claimDetails = _noClaims();
        bytes memory expectedReason;
        if (_tooManyTopics) {
            claimDetails.claimTopics = new uint256[](count);
            expectedReason = "max 5 claim topics at deployment";
        } else {
            claimDetails.issuers = new address[](count);
            claimDetails.issuerClaims = new uint256[][](count);
            expectedReason = "max 5 claim issuers at deployment";
        }

        vm.prank(deployer);
        vm.expectRevert(expectedReason);
        trexFactory.deployTREXSuite("salt", tokenDetails, claimDetails);
    }

    // ----- Helpers -----

    /// @dev Deploys a suite with `_salt` and `_details`, without claim topics or issuers, and returns its token.
    function _deploy(string memory _salt, ITREXFactory.TokenDetails memory _details)
        private
        returns (Token deployedToken)
    {
        vm.prank(deployer);
        trexFactory.deployTREXSuite(_salt, _details, _noClaims());
        deployedToken = Token(trexFactory.getToken(_salt));
    }

    /// @dev `_count` distinct labelled addresses.
    function _agents(string memory _label, uint256 _count) private returns (address[] memory agents) {
        agents = new address[](_count);
        for (uint256 i = 0; i < _count; ++i) {
            agents[i] = makeAddr(string.concat(_label, vm.toString(i)));
        }
    }

}
