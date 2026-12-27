namespace Origo.Bifrost.ServiceManagement;

using Microsoft.Service.Contract;
using Origo.Bifrost;

/// <summary>Implements Service.Contract.Sign through the native service contract lifecycle.</summary>
codeunit 10076151 "Svc Contract Sign Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori"
{
    Access = Internal;
    TableNo = "Message Argument ori";

    trigger OnRun()
    begin
        ExecuteBifrostTask(Rec);
    end;

    /// <summary>Checks licensing, version and the write role before the isolated operation.</summary>
    procedure ExecuteBifrostTask(var Argument: Record "Message Argument ori")
    var
        Processor: Codeunit "Svc Contract Proc ori";
        WriteCheck: Codeunit "Svc Write Check ori";
    begin
        Argument.AssertIsLicensed();
        Argument.AssertVersion1();
        WriteCheck.AssertCanWrite('Service.Contract.Sign');
        Processor.Execute(Argument);
    end;

    /// <summary>Allows discovery without reading service data.</summary>
    procedure IsEnabled(): Boolean
    begin
        exit(true);
    end;

    /// <summary>Returns the service contract scope.</summary>
    procedure GetFilterTableNo(): Integer
    begin
        exit(Database::"Service Contract Header");
    end;

    /// <summary>Returns the inbound direction.</summary>
    procedure GetMessageDirection(): Enum "Msg Direction ori"
    begin
        exit("Msg Direction ori"::Inbound);
    end;

    /// <summary>Describes the operation in the caller's language.</summary>
    procedure GetDescription(): Text[250]
    var
        DescriptionLbl: Label 'Signs a service contract and optionally creates its first unposted invoice.', Comment = 'is-IS=Undirritar þjónustusamning og stofnar fyrsta óbókaða reikninginn ef þess er óskað.';
    begin
        exit(DescriptionLbl);
    end;

    /// <summary>Returns localized discovery terms.</summary>
    procedure GetKeywords(): Text
    var
        KeywordsLbl: Label 'service contract, contract quote, sign, lock, unlock', Comment = 'is-IS=þjónustusamningur, samningstilboð, undirrita, læsa, opna';
    begin
        exit(KeywordsLbl);
    end;

    /// <summary>Returns localized selection guidance.</summary>
    procedure GetSelectionDescription(): Text
    begin
        exit(GetDescription());
    end;

    /// <summary>Returns the envelope help chapter.</summary>
    procedure GetEnvelope(var Envelope: JsonObject): Boolean
    var
        Help: Codeunit "Svc Contract Help ori";
    begin
        Help.GetEnvelope(Envelope, 'Sign');
        exit(true);
    end;

    /// <summary>Returns the target help chapter.</summary>
    procedure GetTarget(var Target: JsonArray): Boolean
    var
        Help: Codeunit "Svc Contract Help ori";
    begin
        Help.GetTarget(Target, 'Sign');
        exit(true);
    end;

    /// <summary>Returns the parameters help chapter.</summary>
    procedure GetParameters(var Parameters: JsonArray): Boolean
    var
        Help: Codeunit "Svc Contract Help ori";
    begin
        Help.GetParameters(Parameters, 'Sign');
        exit(true);
    end;

    /// <summary>Returns the response help chapter.</summary>
    procedure GetResponse(var Response: JsonObject): Boolean
    var
        Help: Codeunit "Svc Contract Help ori";
    begin
        Help.GetResponse(Response, 'Sign');
        exit(true);
    end;

    /// <summary>Returns the errors help chapter.</summary>
    procedure GetErrors(var Errors: JsonArray): Boolean
    var
        Help: Codeunit "Svc Contract Help ori";
    begin
        Help.GetErrors(Errors, 'Sign');
        exit(true);
    end;

    /// <summary>Returns the effect help chapter.</summary>
    procedure GetEffect(var Effect: JsonObject): Boolean
    var
        Help: Codeunit "Svc Contract Help ori";
    begin
        Help.GetEffect(Effect, 'Sign');
        exit(true);
    end;

    /// <summary>Returns the related help chapter.</summary>
    procedure GetRelated(var Related: JsonArray): Boolean
    var
        Help: Codeunit "Svc Contract Help ori";
    begin
        Help.GetRelated(Related, 'Sign');
        exit(true);
    end;

    /// <summary>Returns the workflow help chapter.</summary>
    procedure GetWorkflow(var Workflow: JsonObject): Boolean
    var
        Help: Codeunit "Svc Contract Help ori";
    begin
        Help.GetWorkflow(Workflow, 'Sign');
        exit(true);
    end;

    /// <summary>Returns the examples help chapter.</summary>
    procedure GetExamples(var Examples: JsonArray): Boolean
    var
        Help: Codeunit "Svc Contract Help ori";
    begin
        Help.GetExamples(Examples, 'Sign');
        exit(true);
    end;

    /// <summary>Uses standard metering.</summary>
    procedure GetMetering(var Metering: JsonObject): Boolean
    begin
        exit(false);
    end;

    /// <summary>Explains transaction and retry behavior.</summary>
    procedure GetNotes(var Notes: Text): Boolean
    begin
        Notes := 'The native operation runs without prompts. Failed operations roll back. Omit Commit keeps the caller transaction. Conversion files and removes the quote and already signs the contract; retrying the removed quote returns RecordNotFound. Locking a signed contract with new lines requires the native addendum workflow in the client.' +
            ' A repeated call on a signed, locked contract is accepted: it answers Success and changes nothing. It creates no new filed contract, ledger entry or invoice, also with createInvoice: true. Success with contractStatus Signed therefore does not prove that this call signed the contract. If you must know, read the contract status before the call. The repeated call still needs expectedCount: 1.' +
            ' On a signed contract that is open for changes, for example after Service.Contract.Unlock, the call locks the contract and signs nothing. Service.Contract.Lock is the normal way to finish an edit. The checks for locking apply, and a contract with new lines is refused.';
        exit(true);
    end;

    /// <summary>Describes the contract lifecycle.</summary>
    procedure GetOverview(var Overview: Text): Boolean
    begin
        Overview := 'Convert an accepted contract quote, or sign an existing unsigned contract. Unlock a contract to edit it, then lock it again. Any invoice created remains unposted.';
        exit(true);
    end;
}
