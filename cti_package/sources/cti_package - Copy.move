module cti_package::cti_package {
    use sui::clock::{Self, Clock};
    use sui::object::{Self, UID};
    use sui::transfer;
    use sui::tx_context::{Self, TxContext};
    use std::vector;

    const E_NOT_MANAGER: u64 = 1;
    const E_NOT_PRODUCER: u64 = 2;
    const E_INVALID_TIER: u64 = 3;
    const E_INVALID_CTI_INDEX: u64 = 4;

    public struct ProducerProfile has copy, drop, store {
        address: address,
        reputation: u64,
    }

    public struct CTIRecord has copy, drop, store {
        producer: address,
        content: vector<u8>,
        tier: u8,
        created_at_ms: u64,
    }

    public struct CTICollection has key {
        id: UID,
        manager: address,
        producers: vector<ProducerProfile>,
        ctis: vector<CTIRecord>,
    }

    public fun create_cti_collection(ctx: &mut TxContext) {
        let collection = CTICollection {
            id: object::new(ctx),
            manager: tx_context::sender(ctx),
            producers: vector[],
            ctis: vector[],
        };

        transfer::share_object(collection);
    }

    public fun register_producer(
        collection: &mut CTICollection,
        producer: address,
        ctx: &mut TxContext
    ) {
        assert!(
            tx_context::sender(ctx) == collection.manager,
            E_NOT_MANAGER
        );

        let profile = ProducerProfile {
            address: producer,
            reputation: 0,
        };

        vector::push_back(&mut collection.producers, profile);
    }

    public fun create_cti(
        collection: &mut CTICollection,
        content: vector<u8>,
        tier: u8,
        clock: &Clock,
        ctx: &mut TxContext
    ) {
        let producer = tx_context::sender(ctx);

        let (is_registered, _) =
            find_producer(&collection.producers, producer);

        assert!(is_registered, E_NOT_PRODUCER);
        assert!(tier >= 1 && tier <= 4, E_INVALID_TIER);

        let cti = CTIRecord {
            producer,
            content,
            tier,
            created_at_ms: clock::timestamp_ms(clock),
        };

        vector::push_back(&mut collection.ctis, cti);
    }

    public fun access_cti(
        collection: &mut CTICollection,
        cti_index: u64
    ): vector<u8> {
        assert!(
            cti_index < vector::length(&collection.ctis),
            E_INVALID_CTI_INDEX
        );

        let cti = vector::borrow(&collection.ctis, cti_index);
        let producer = cti.producer;

        let (_, producer_index) =
            find_producer(&collection.producers, producer);

        let profile =
            vector::borrow_mut(&mut collection.producers, producer_index);

        profile.reputation = profile.reputation + 1;

        copy_bytes(&cti.content)
    }

    public fun producer_reputation(
        collection: &CTICollection,
        producer: address
    ): u64 {
        let (is_registered, index) =
            find_producer(&collection.producers, producer);

        assert!(is_registered, E_NOT_PRODUCER);

        vector::borrow(&collection.producers, index).reputation
    }

    fun copy_bytes(bytes: &vector<u8>): vector<u8> {
		let mut copied = vector[];
        let mut index = 0;
        let length = vector::length(bytes);

        while (index < length) {
            let byte = *vector::borrow(bytes, index);
            vector::push_back(&mut copied, byte);
            index = index + 1;
        };

        copied
    }

    fun find_producer(
        producers: &vector<ProducerProfile>,
        producer: address
    ): (bool, u64) {
        let mut index = 0;
        let count = vector::length(producers);

        while (index < count) {
            let profile = vector::borrow(producers, index);

            if (profile.address == producer) {
                return (true, index)
            };

            index = index + 1;
        };

        (false, 0)
    }
}