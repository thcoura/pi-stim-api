// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 thcoura
// pi_tb_pkg.sv — PI Testbench Package
//
// Declares shared types and severity enumeration.
// All testbench communication state now lives inside pi_comm_slave.sv.
// This package only carries declarations shared across checker modules.

`ifndef PI_TB_PKG_SV
`define PI_TB_PKG_SV

package pi_tb_pkg;

  // Message severity enumeration — six levels
  typedef enum logic [2:0] {
    PI_SEV_DEBUG = 3'd0,
    PI_SEV_TRACE = 3'd1,
    PI_SEV_INFO  = 3'd2,
    PI_SEV_WARN  = 3'd3,
    PI_SEV_ERROR = 3'd4,
    PI_SEV_FATAL = 3'd5
  } pi_severity_t;

  // Helper: severity enum → printable string
  function automatic string pi_sev_str(pi_severity_t s);
    case (s)
      PI_SEV_DEBUG: return "DEBUG";
      PI_SEV_TRACE: return "TRACE";
      PI_SEV_INFO:  return "INFO ";
      PI_SEV_WARN:  return "WARN ";
      PI_SEV_ERROR: return "ERROR";
      PI_SEV_FATAL: return "FATAL";
      default:      return "?????";
    endcase
  endfunction

  // -------------------------------------------------------------------------
  // Global SV error counter
  // Incremented by every protocol checker and WCK monitor when $error fires.
  // pi_comm_slave reads this variable to serve the SV_ERR_COUNT register,
  // which C reads at shutdown via PI_COMM_SVERR.
  // Using a package variable removes all hierarchical references from the
  // checker and monitor modules — they are fully self-contained.
  // -------------------------------------------------------------------------
  int unsigned sv_err_count = 0;

  // Helper: bus tag → full protocol name
  function automatic string pi_bus_full_name(string tag);
    case (tag)
      "AHB"  : return "AHB";
      "APB"  : return "APB";
      "AXI"  : return "AXI3";
      "AXI4" : return "AXI4";
      "AXI4S": return "AXI4-Stream";
      "ACE"  : return "ACE";
      default: return tag;
    endcase
  endfunction

endpackage : pi_tb_pkg

`endif // PI_TB_PKG_SV
