import hashlib
import secrets

from odoo import api, fields, models

KEY_CHARS = "SDFMO9W738RKJSDFVSDV"  # tanpa karakter ambigu


def normalize_key(key):
    return (key or '').strip().upper()


def hash_key(key):
    return hashlib.sha256(normalize_key(key).encode()).hexdigest()


def make_key():
    part = lambda: ''.join(secrets.choice(KEY_CHARS) for _ in range(4))
    return '-'.join(part() for _ in range(4))


class KeySystemKey(models.Model):
    _name = 'keysystem.key'
    _description = 'License Key'
    _order = 'id desc'

    key_hash = fields.Char(required=True, index=True, copy=False, readonly=True)
    key_preview = fields.Char(string='Key', readonly=True)
    hwid = fields.Char(string='HWID', copy=False, readonly=True)
    bound_at = fields.Datetime(string='Terikat Sejak', copy=False, readonly=True)
    last_used = fields.Datetime(string='Terakhir Dipakai', copy=False, readonly=True)
    expires_at = fields.Datetime(string='Kedaluwarsa')
    revoked = fields.Boolean(string='Dicabut', default=False)
    note = fields.Char(string='Catatan')
    state = fields.Selection(
        [('active', 'Aktif'), ('revoked', 'Dicabut'), ('expired', 'Kedaluwarsa')],
        compute='_compute_state', string='Status',
    )

    _sql_constraints = [
        ('key_hash_uniq', 'unique(key_hash)', 'Key sudah ada.'),
    ]

    @api.depends('revoked', 'expires_at')
    def _compute_state(self):
        now = fields.Datetime.now()
        for rec in self:
            if rec.revoked:
                rec.state = 'revoked'
            elif rec.expires_at and rec.expires_at < now:
                rec.state = 'expired'
            else:
                rec.state = 'active'

    def action_revoke(self):
        self.write({'revoked': True})

    def action_reset_hwid(self):
        self.write({'hwid': False, 'bound_at': False})

    def action_restore(self):
        self.write({'revoked': False})

    @api.model
    def verify(self, key, hwid):
        """Return (http_status, payload dict) untuk endpoint verifikasi."""
        if not key or not hwid:
            return 400, {'ok': False, 'reason': 'key dan hwid wajib diisi'}

        rec = self.sudo().search([('key_hash', '=', hash_key(key))], limit=1)
        if not rec:
            return 404, {'ok': False, 'reason': 'Key tidak valid'}
        if rec.revoked:
            return 403, {'ok': False, 'reason': 'Key sudah dicabut'}
        if rec.expires_at and rec.expires_at < fields.Datetime.now():
            return 403, {'ok': False, 'reason': 'Key sudah kedaluwarsa'}

        # Aturan 1 key = 1 HWID
        if not rec.hwid:
            rec.write({'hwid': hwid, 'bound_at': fields.Datetime.now()})
        elif rec.hwid != hwid:
            return 403, {'ok': False, 'reason': 'Key sudah terikat ke perangkat lain'}

        rec.last_used = fields.Datetime.now()

        script = self.env['ir.config_parameter'].sudo().get_param('keysystem.script_lua')
        if not script:
            return 500, {'ok': False, 'reason': 'Script belum dikonfigurasi di server'}
        return 200, {'ok': True, 'script': script}

    @api.model
    def status(self, key):
        """Cek status key tanpa mengikat HWID."""
        rec = self.sudo().search([('key_hash', '=', hash_key(key))], limit=1)
        if not rec:
            return 404, {'ok': False, 'reason': 'Key tidak valid'}
        if rec.revoked:
            return 200, {'ok': False, 'reason': 'Key sudah dicabut'}
        if rec.expires_at and rec.expires_at < fields.Datetime.now():
            return 200, {'ok': False, 'reason': 'Key sudah kedaluwarsa'}
        return 200, {
            'ok': True,
            'reason': 'Key aktif',
            'bound': bool(rec.hwid),
            'expiresAt': rec.expires_at and fields.Datetime.to_string(rec.expires_at) or None,
        }
