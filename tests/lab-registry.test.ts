
import { describe, expect, it, beforeEach } from "vitest";
import { Cl } from "@stacks/transactions";

// Test constants
const CONTRACT_NAME = "lab-registry";

// Get test accounts
const accounts = simnet.getAccounts();
const deployer = accounts.get("deployer")!;
const wallet1 = accounts.get("wallet_1")!;
const wallet2 = accounts.get("wallet_2")!;
const wallet3 = accounts.get("wallet_3")!;
const wallet4 = accounts.get("wallet_4")!;

// Helper functions for testing
function registerLab(
  sender: string,
  labId: string,
  labName: string,
  university: string,
  metadata: string,
  admin: string
) {
  return simnet.callPublicFn(
    CONTRACT_NAME,
    "register-lab",
    [
      Cl.principal(labId),
      Cl.stringAscii(labName),
      Cl.stringAscii(university),
      Cl.stringAscii(metadata),
      Cl.principal(admin)
    ],
    sender
  );
}

function getLab(labId: string, caller: string = labId) {
  return simnet.callReadOnlyFn(
    CONTRACT_NAME,
    "get-lab",
    [Cl.principal(labId)],
    caller
  );
}

function isLabVerified(labId: string, caller: string = labId) {
  return simnet.callReadOnlyFn(
    CONTRACT_NAME,
    "is-lab-verified",
    [Cl.principal(labId)],
    caller
  );
}

function verifyLab(sender: string, labId: string) {
  return simnet.callPublicFn(
    CONTRACT_NAME,
    "verify-lab",
    [Cl.principal(labId)],
    sender
  );
}

function updateLabInfo(
  sender: string,
  labId: string,
  labName: string,
  university: string,
  metadata: string
) {
  return simnet.callPublicFn(
    CONTRACT_NAME,
    "update-lab-info",
    [
      Cl.principal(labId),
      Cl.stringAscii(labName),
      Cl.stringAscii(university),
      Cl.stringAscii(metadata)
    ],
    sender
  );
}

function transferLabAdmin(sender: string, labId: string, newAdmin: string) {
  return simnet.callPublicFn(
    CONTRACT_NAME,
    "transfer-lab-admin",
    [Cl.principal(labId), Cl.principal(newAdmin)],
    sender
  );
}

function removeLab(sender: string, labId: string) {
  return simnet.callPublicFn(
    CONTRACT_NAME,
    "remove-lab",
    [Cl.principal(labId)],
    sender
  );
}

function getTotalLabs(caller: string = deployer) {
  return simnet.callReadOnlyFn(
    CONTRACT_NAME,
    "get-total-labs",
    [],
    caller
  );
}

function getContractInfo(caller: string = deployer) {
  return simnet.callReadOnlyFn(
    CONTRACT_NAME,
    "get-contract-info",
    [],
    caller
  );
}

describe("LabRegistry Contract Tests", () => {
  beforeEach(() => {
    // Reset simnet state before each test
    simnet.setEpoch("3.0");
  });

  describe("Contract Initialization", () => {
    it("should initialize with correct contract info", () => {
      const { result } = getContractInfo();
      expect(result).toBeOk(
        Cl.tuple({
          name: Cl.stringAscii("Lab Registry"),
          version: Cl.stringAscii("1.0.0"),
          "total-labs": Cl.uint(0),
          "contract-owner": Cl.principal(deployer)
        })
      );
    });

    it("should start with zero total labs", () => {
      const { result } = getTotalLabs();
      expect(result).toBeUint(0);
    });
  });

  describe("Lab Registration", () => {
    it("should allow contract owner to register a lab successfully", () => {
      const labName = "AI Research Lab";
      const university = "MIT";
      const metadata = "Artificial Intelligence and Machine Learning research";

      const { result } = registerLab(deployer, wallet1, labName, university, metadata, wallet2);
      expect(result).toBeOk(Cl.bool(true));

      // Verify lab was registered
      const { result: labData } = getLab(wallet1);
      expect(labData).toBeSome(
        Cl.tuple({
          name: Cl.stringAscii(labName),
          university: Cl.stringAscii(university),
          verified: Cl.bool(false),
          metadata: Cl.stringAscii(metadata),
          "registration-height": Cl.uint(simnet.blockHeight),
          admin: Cl.principal(wallet2)
        })
      );

      // Check total labs increased
      const { result: totalLabs } = getTotalLabs();
      expect(totalLabs).toBeUint(1);

      // Check lab is not verified initially
      const { result: isVerified } = isLabVerified(wallet1);
      expect(isVerified).toBeBool(false);
    });

    it("should reject lab registration from unauthorized users", () => {
      const { result } = registerLab(wallet1, wallet2, "Test Lab", "Test University", "Test metadata", wallet3);
      expect(result).toBeErr(Cl.uint(100)); // err-unauthorized

      // Verify lab was not registered
      const { result: labData } = getLab(wallet2);
      expect(labData).toBeNone();

      // Total labs should still be zero
      const { result: totalLabs } = getTotalLabs();
      expect(totalLabs).toBeUint(0);
    });

    it("should validate lab registration inputs", () => {
      // Test empty lab name
      let { result } = registerLab(deployer, wallet1, "", "MIT", "metadata", wallet2);
      expect(result).toBeErr(Cl.uint(200)); // err-invalid-lab-name

      // Test empty university
      ({ result } = registerLab(deployer, wallet1, "Lab Name", "", "metadata", wallet2));
      expect(result).toBeErr(Cl.uint(201)); // err-invalid-university

      // Test very long metadata (over 500 chars)
      const longMetadata = "a".repeat(501);
      ({ result } = registerLab(deployer, wallet1, "Lab Name", "University", longMetadata, wallet2));
      expect(result).toBeErr(Cl.uint(202)); // err-invalid-metadata
    });

    it("should prevent duplicate lab registration", () => {
      // Register a lab first
      const { result: firstResult } = registerLab(deployer, wallet1, "Lab 1", "MIT", "metadata", wallet2);
      expect(firstResult).toBeOk(Cl.bool(true));

      // Try to register the same lab ID again
      const { result: secondResult } = registerLab(deployer, wallet1, "Lab 2", "Stanford", "different metadata", wallet3);
      expect(secondResult).toBeErr(Cl.uint(203)); // err-lab-already-exists
    });
  });

  describe("Lab Verification", () => {
    beforeEach(() => {
      // Register a lab for verification tests
      registerLab(deployer, wallet1, "Test Lab", "MIT", "Test metadata", wallet2);
    });

    it("should allow contract owner to verify a lab", () => {
      const { result } = verifyLab(deployer, wallet1);
      expect(result).toBeOk(Cl.bool(true));

      // Check lab is now verified
      const { result: isVerified } = isLabVerified(wallet1);
      expect(isVerified).toBeBool(true);

      // Check lab data shows verified status
      const { result: labData } = getLab(wallet1);
      const lab = labData.expectSome();
      expect(lab).toHaveTupleKey("verified", Cl.bool(true));
    });

    it("should reject verification from unauthorized users", () => {
      const { result } = verifyLab(wallet1, wallet1);
      expect(result).toBeErr(Cl.uint(100)); // err-unauthorized

      // Lab should still be unverified
      const { result: isVerified } = isLabVerified(wallet1);
      expect(isVerified).toBeBool(false);
    });

    it("should prevent double verification", () => {
      // Verify lab first
      verifyLab(deployer, wallet1);

      // Try to verify again
      const { result } = verifyLab(deployer, wallet1);
      expect(result).toBeErr(Cl.uint(301)); // err-lab-already-verified
    });

    it("should allow revoking lab verification", () => {
      // Verify lab first
      verifyLab(deployer, wallet1);

      // Revoke verification
      const { result } = simnet.callPublicFn(
        CONTRACT_NAME,
        "revoke-lab-verification",
        [Cl.principal(wallet1)],
        deployer
      );
      expect(result).toBeOk(Cl.bool(true));

      // Check lab is no longer verified
      const { result: isVerified } = isLabVerified(wallet1);
      expect(isVerified).toBeBool(false);
    });
  });

  describe("Lab Information Updates", () => {
    beforeEach(() => {
      // Register a lab for update tests
      registerLab(deployer, wallet1, "Original Lab", "MIT", "Original metadata", wallet2);
    });

    it("should allow lab admin to update lab information", () => {
      const newName = "Updated Lab Name";
      const newUniversity = "Stanford";
      const newMetadata = "Updated research focus";

      const { result } = updateLabInfo(wallet2, wallet1, newName, newUniversity, newMetadata);
      expect(result).toBeOk(Cl.bool(true));

      // Verify updates
      const { result: labData } = getLab(wallet1);
      const lab = labData.expectSome();
      expect(lab).toHaveTupleKey("name", Cl.stringAscii(newName));
      expect(lab).toHaveTupleKey("university", Cl.stringAscii(newUniversity));
      expect(lab).toHaveTupleKey("metadata", Cl.stringAscii(newMetadata));
    });

    it("should allow contract owner to update lab information", () => {
      const newName = "Owner Updated Lab";
      const newUniversity = "Harvard";
      const newMetadata = "Owner updated metadata";

      const { result } = updateLabInfo(deployer, wallet1, newName, newUniversity, newMetadata);
      expect(result).toBeOk(Cl.bool(true));

      // Verify updates
      const { result: labData } = getLab(wallet1);
      const lab = labData.expectSome();
      expect(lab).toHaveTupleKey("name", Cl.stringAscii(newName));
    });

    it("should reject updates from unauthorized users", () => {
      const { result } = updateLabInfo(wallet3, wallet1, "Unauthorized Update", "Hacker University", "Bad metadata");
      expect(result).toBeErr(Cl.uint(100)); // err-unauthorized

      // Verify no changes were made
      const { result: labData } = getLab(wallet1);
      const lab = labData.expectSome();
      expect(lab).toHaveTupleKey("name", Cl.stringAscii("Original Lab"));
    });

    it("should validate update inputs", () => {
      // Test empty lab name
      let { result } = updateLabInfo(wallet2, wallet1, "", "MIT", "metadata");
      expect(result).toBeErr(Cl.uint(200)); // err-invalid-lab-name

      // Test empty university
      ({ result } = updateLabInfo(wallet2, wallet1, "Lab Name", "", "metadata"));
      expect(result).toBeErr(Cl.uint(201)); // err-invalid-university

      // Test very long metadata
      const longMetadata = "a".repeat(501);
      ({ result } = updateLabInfo(wallet2, wallet1, "Lab Name", "University", longMetadata));
      expect(result).toBeErr(Cl.uint(202)); // err-invalid-metadata
    });
  });

  describe("Lab Admin Transfer", () => {
    beforeEach(() => {
      // Register a lab for admin transfer tests
      registerLab(deployer, wallet1, "Test Lab", "MIT", "Test metadata", wallet2);
    });

    it("should allow current admin to transfer admin rights", () => {
      const { result } = transferLabAdmin(wallet2, wallet1, wallet3);
      expect(result).toBeOk(Cl.bool(true));

      // Verify admin was transferred
      const { result: labData } = getLab(wallet1);
      const lab = labData.expectSome();
      expect(lab).toHaveTupleKey("admin", Cl.principal(wallet3));

      // Verify new admin can update lab
      const { result: updateResult } = updateLabInfo(wallet3, wallet1, "New Admin Updated", "MIT", "Updated by new admin");
      expect(updateResult).toBeOk(Cl.bool(true));

      // Verify old admin can no longer update
      const { result: oldAdminResult } = updateLabInfo(wallet2, wallet1, "Old Admin Try", "MIT", "Should fail");
      expect(oldAdminResult).toBeErr(Cl.uint(100)); // err-unauthorized
    });

    it("should allow contract owner to transfer admin rights", () => {
      const { result } = transferLabAdmin(deployer, wallet1, wallet4);
      expect(result).toBeOk(Cl.bool(true));

      // Verify admin was transferred
      const { result: labData } = getLab(wallet1);
      const lab = labData.expectSome();
      expect(lab).toHaveTupleKey("admin", Cl.principal(wallet4));
    });

    it("should reject admin transfer from unauthorized users", () => {
      const { result } = transferLabAdmin(wallet3, wallet1, wallet4);
      expect(result).toBeErr(Cl.uint(100)); // err-unauthorized

      // Verify admin was not changed
      const { result: labData } = getLab(wallet1);
      const lab = labData.expectSome();
      expect(lab).toHaveTupleKey("admin", Cl.principal(wallet2));
    });

    it("should reject admin transfer for non-existent lab", () => {
      const { result } = transferLabAdmin(wallet2, wallet4, wallet3);
      expect(result).toBeErr(Cl.uint(204)); // err-lab-not-found
    });
  });

  describe("Lab Removal", () => {
    beforeEach(() => {
      // Register multiple labs for removal tests
      registerLab(deployer, wallet1, "Lab 1", "MIT", "Lab 1 metadata", wallet2);
      registerLab(deployer, wallet2, "Lab 2", "Stanford", "Lab 2 metadata", wallet3);
    });

    it("should allow contract owner to remove a lab", () => {
      // Verify lab exists initially
      const { result: initialData } = getLab(wallet1);
      expect(initialData).toBeSome();

      // Get initial total labs
      const { result: initialTotal } = getTotalLabs();
      expect(initialTotal).toBeUint(2);

      // Remove lab
      const { result } = removeLab(deployer, wallet1);
      expect(result).toBeOk(Cl.bool(true));

      // Verify lab was removed
      const { result: removedData } = getLab(wallet1);
      expect(removedData).toBeNone();

      // Verify total labs decreased
      const { result: newTotal } = getTotalLabs();
      expect(newTotal).toBeUint(1);

      // Verify other lab still exists
      const { result: otherLabData } = getLab(wallet2);
      expect(otherLabData).toBeSome();
    });

    it("should reject lab removal from unauthorized users", () => {
      const { result } = removeLab(wallet1, wallet1);
      expect(result).toBeErr(Cl.uint(100)); // err-unauthorized

      // Verify lab still exists
      const { result: labData } = getLab(wallet1);
      expect(labData).toBeSome();

      // Verify total labs unchanged
      const { result: totalLabs } = getTotalLabs();
      expect(totalLabs).toBeUint(2);
    });

    it("should reject removal of non-existent lab", () => {
      const { result } = removeLab(deployer, wallet4);
      expect(result).toBeErr(Cl.uint(204)); // err-lab-not-found
    });
  });

  describe("Read-Only Functions", () => {
    beforeEach(() => {
      // Register and verify a lab for read-only tests
      registerLab(deployer, wallet1, "Test Lab", "MIT", "Test metadata", wallet2);
      verifyLab(deployer, wallet1);
    });

    it("should correctly return lab admin", () => {
      const { result } = simnet.callReadOnlyFn(
        CONTRACT_NAME,
        "get-lab-admin",
        [Cl.principal(wallet1)],
        deployer
      );
      expect(result).toBeSome(Cl.principal(wallet2));

      // Test non-existent lab
      const { result: nonExistentResult } = simnet.callReadOnlyFn(
        CONTRACT_NAME,
        "get-lab-admin",
        [Cl.principal(wallet4)],
        deployer
      );
      expect(nonExistentResult).toBeNone();
    });

    it("should correctly check if user can manage lab", () => {
      // Admin should be able to manage
      let { result } = simnet.callReadOnlyFn(
        CONTRACT_NAME,
        "can-manage-lab",
        [Cl.principal(wallet1), Cl.principal(wallet2)],
        deployer
      );
      expect(result).toBeBool(true);

      // Contract owner should be able to manage
      ({ result } = simnet.callReadOnlyFn(
        CONTRACT_NAME,
        "can-manage-lab",
        [Cl.principal(wallet1), Cl.principal(deployer)],
        deployer
      ));
      expect(result).toBeBool(true);

      // Random user should not be able to manage
      ({ result } = simnet.callReadOnlyFn(
        CONTRACT_NAME,
        "can-manage-lab",
        [Cl.principal(wallet1), Cl.principal(wallet3)],
        deployer
      ));
      expect(result).toBeBool(false);
    });
  });

  describe("Edge Cases and Error Handling", () => {
    it("should handle operations on non-existent labs", () => {
      // Try to verify non-existent lab
      let { result } = verifyLab(deployer, wallet1);
      expect(result).toBeErr(Cl.uint(204)); // err-lab-not-found

      // Try to update non-existent lab
      ({ result } = updateLabInfo(deployer, wallet1, "Name", "University", "metadata"));
      expect(result).toBeErr(Cl.uint(204)); // err-lab-not-found

      // Try to revoke verification of non-existent lab
      ({ result } = simnet.callPublicFn(
        CONTRACT_NAME,
        "revoke-lab-verification",
        [Cl.principal(wallet1)],
        deployer
      ));
      expect(result).toBeErr(Cl.uint(204)); // err-lab-not-found
    });

    it("should handle maximum string lengths correctly", () => {
      // Test maximum valid lengths
      const maxName = "a".repeat(100);
      const maxUniversity = "b".repeat(100);
      const maxMetadata = "c".repeat(500);

      const { result } = registerLab(deployer, wallet1, maxName, maxUniversity, maxMetadata, wallet2);
      expect(result).toBeOk(Cl.bool(true));

      // Verify data was stored correctly
      const { result: labData } = getLab(wallet1);
      const lab = labData.expectSome();
      expect(lab).toHaveTupleKey("name", Cl.stringAscii(maxName));
      expect(lab).toHaveTupleKey("university", Cl.stringAscii(maxUniversity));
      expect(lab).toHaveTupleKey("metadata", Cl.stringAscii(maxMetadata));
    });
  });
});
