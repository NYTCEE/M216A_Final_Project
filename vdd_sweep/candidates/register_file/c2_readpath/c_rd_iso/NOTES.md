# register_file c2_readpath/c_rd_iso
One-hot decoded AND-OR read tree with operand isolation: read selects are ANDed with rd_en, so the
read tree stays at 0 unless a read is in progress. rdata registered and loaded only on reads.
