/* Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
 * SPDX-License-Identifier: GPL-2.0-or-later */
/* Forward a ringing call without answering it (fork #1; ENGINE.md "Forwarding a ringing call").
 * Kept apart from shim.c, which follows upstream. */
#include "CPJSUA.h"
#include <pjsua-lib/pjsua_internal.h>   /* acquire_call */
#include <string.h>

pj_status_t cpjsua_call_redirect(pjsua_call_id call_id, const char *target, unsigned code)
{
    pjsua_call *call;
    pjsip_dialog *dlg = NULL;
    pjsip_tx_data *tdata = NULL;
    pjsip_hdr *h;
    pjsip_contact_hdr *contact;
    const pj_str_t hname = { "Contact", 7 };
    char *value;
    size_t len;
    pj_status_t status;

    if (!target || !*target || code < 300 || code > 399)
        return PJ_EINVAL;
    status = acquire_call("cpjsua_call_redirect()", call_id, &call, &dlg);
    if (status != PJ_SUCCESS)
        return status;
    if (!call->inv || call->inv->role != PJSIP_ROLE_UAS || call->inv->state >= PJSIP_INV_STATE_CONNECTING) {
        pjsip_dlg_dec_lock(dlg);
        return PJ_EINVALIDOP;
    }
    status = pjsip_inv_answer(call->inv, (int)code, NULL, NULL, &tdata);
    if (status != PJ_SUCCESS) {
        pjsip_dlg_dec_lock(dlg);
        return status;
    }
    /* The dialog put its own Contact into the 3xx; the redirect target replaces it. */
    while ((h = (pjsip_hdr *)pjsip_msg_find_hdr(tdata->msg, PJSIP_H_CONTACT, NULL)) != NULL)
        pj_list_erase(h);
    len = strlen(target) + 3;
    value = (char *)pj_pool_alloc(tdata->pool, len);
    pj_ansi_snprintf(value, len, "<%s>", target);
    contact = (pjsip_contact_hdr *)pjsip_parse_hdr(tdata->pool, &hname, value, strlen(value), NULL);
    if (!contact) {
        pjsip_tx_data_dec_ref(tdata);
        pjsip_dlg_dec_lock(dlg);
        return PJSIP_EINVALIDURI;
    }
    pjsip_msg_add_hdr(tdata->msg, (pjsip_hdr *)contact);
    status = pjsip_inv_send_msg(call->inv, tdata);
    pjsip_dlg_dec_lock(dlg);
    return status;
}
