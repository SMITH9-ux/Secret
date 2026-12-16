from datetime import timedelta

from odoo import fields, models
from odoo.exceptions import UserError

from .keysystem_key import hash_key, make_key


class KeySystemGenerateWizard(models.TransientModel):
    _name = 'keysystem.generate.wizard'
    _description = 'Generate Key'

    count = fields.Integer(string='Jumlah Key', default=1)
    days = fields.Integer(string='Masa Berlaku (hari)', default=30, help='0 = selamanya')
    note = fields.Char(string='Catatan')
    generated_keys = fields.Text(string='Key yang Dibuat', readonly=True)

    def action_generate(self):
        self.ensure_one()
        if not 1 <= self.count <= 500:
            raise UserError('Jumlah key harus antara 1 dan 500.')

        Key = self.env['keysystem.key'].sudo()
        expires = False
        if self.days > 0:
            expires = fields.Datetime.now() + timedelta(days=self.days)

        keys = []
        for _ in range(self.count):
            key = make_key()
            while Key.search_count([('key_hash', '=', hash_key(key))]):
                key = make_key()
            Key.create({
                'key_hash': hash_key(key),
                'key_preview': key[:4] + '-****-****-' + key[-4:],
                'expires_at': expires,
                'note': self.note or '',
            })
            keys.append(key)

        # Key asli hanya ditampilkan sekali di wizard ini
        self.generated_keys = '\n'.join(keys)
        return {
            'type': 'ir.actions.act_window',
            'res_model': self._name,
            'res_id': self.id,
            'view_mode': 'form',
            'target': 'new',
        }
